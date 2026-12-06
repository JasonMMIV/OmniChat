import 'dart:async';
import 'dart:collection';
import 'dart:convert';
import 'dart:io' show Process, HttpClient, ContentType;

import '../../logger.dart';
import '../models/models.dart';
import 'event_source.dart';

final Logger _logger = Logger('mcp_client.transport');

/// Abstract base class for client transport implementations
abstract class ClientTransport {
  /// Stream of incoming messages
  Stream<dynamic> get onMessage;

  /// Future that completes when the transport is closed
  Future<void> get onClose;

  /// Send a message through the transport
  void send(dynamic message);

  /// Close the transport
  void close();
}

/// Transport implementation using standard input/output streams
class StdioClientTransport implements ClientTransport {
  final Process _process;
  final _messageController = StreamController<dynamic>.broadcast();
  final List<StreamSubscription> _processSubscriptions = [];
  final _closeCompleter = Completer<void>();

  /// Kept separately from [_processSubscriptions] so a natural exit can drain
  /// the pipe before cancelling it.
  StreamSubscription? _stderrSubscription;
  Timer? _stderrDrainTimer;

  // Message queue for synchronized sending
  final _messageQueue = Queue<String>();
  bool _isSending = false;

  // Idempotent cleanup guard: close(), a transport error and a stream closure
  // can all race. Terminating a process tree twice can kill a PID that the OS
  // already reused, so the first caller owns cleanup.
  bool _cleanedUp = false;

  /// Owns process-tree termination (Windows Job Object / taskkill).
  final FutureOr<void> Function(int pid)? _onProcessTerminate;

  /// Bounded tail of stderr used to explain startup/call failures.
  static const int _maxStderrChars = 8192;
  String _stderrTail = '';

  StdioClientTransport._internal(this._process, this._onProcessTerminate) {
    _initialize();
  }

  /// Create a new STDIO transport by spawning a process.
  ///
  /// [includeParentEnvironment] is forwarded to [Process.start]; scoped MCP
  /// sessions pass `false` together with a scrubbed [environment] so no
  /// ambient secrets reach the child. [onProcessStarted] runs immediately
  /// after spawn (attach a Job Object / pid registry); [onProcessTerminate]
  /// runs from `_cleanup()` before the plain `kill()` fallback.
  static Future<StdioClientTransport> create({
    required String command,
    List<String> arguments = const [],
    String? workingDirectory,
    Map<String, String>? environment,
    bool includeParentEnvironment = true,
    void Function(Process process)? onProcessStarted,
    FutureOr<void> Function(int pid)? onProcessTerminate,
  }) async {
    _logger.debug('Starting process: $command ${arguments.join(' ')}');

    final process = await Process.start(
      command,
      arguments,
      workingDirectory: workingDirectory,
      environment: environment,
      includeParentEnvironment: includeParentEnvironment,
      runInShell: false,
    );

    if (onProcessStarted != null) {
      try {
        onProcessStarted(process);
      } catch (e) {
        _logger.debug('onProcessStarted callback failed: $e');
      }
    }

    return StdioClientTransport._internal(process, onProcessTerminate);
  }

  /// Last 8 KB of the child's stderr (diagnostics only; never protocol data).
  String get recentStderr => _stderrTail;

  void _initialize() {
    _logger.debug('Initializing STDIO transport');

    // Process stdout stream and handle messages. `allowMalformed` is
    // mandatory on Windows: a cp950/console-code-page line from a server (or
    // a tool printing non-UTF-8 bytes) must not kill the transport with a
    // FormatException.
    var stdoutSubscription = _process.stdout
        .transform(const Utf8Decoder(allowMalformed: true))
        .transform(const LineSplitter())
        .where((line) => line.isNotEmpty)
        .map((line) {
          try {
            _logger.debug('Raw received line: $line');
            final parsedMessage = jsonDecode(line);
            _logger.debug('Parsed message: $parsedMessage');
            return parsedMessage;
          } catch (e) {
            _logger.debug('JSON parsing error: $e');
            _logger.debug('Problematic line: $line');
            return null;
          }
        })
        .where((message) => message != null)
        .listen(
          (message) {
            _logger.debug('Processing message: $message');
            if (!_messageController.isClosed) {
              _messageController.add(message);
            }
          },
          onError: (error) {
            _logger.debug('Stream error: $error');
            _handleTransportError(error);
          },
          onDone: () {
            _logger.debug('stdout stream done');
            _handleStreamClosure();
          },
          cancelOnError: false,
        );

    // Store subscription for cleanup
    _processSubscriptions.add(stdoutSubscription);

    // Log stderr output and keep a bounded tail for diagnostics.
    _stderrSubscription = _process.stderr
        .transform(const Utf8Decoder(allowMalformed: true))
        .transform(const LineSplitter())
        .listen(
          (line) {
            _logger.debug('Server stderr: $line');
            _appendStderr('$line\n');
          },
          onDone: () {
            _stderrDrainTimer?.cancel();
            _stderrDrainTimer = null;
            _stderrSubscription = null;
          },
          onError: (Object _) {
            _stderrDrainTimer?.cancel();
            _stderrDrainTimer = null;
            _stderrSubscription = null;
          },
          cancelOnError: false,
        );

    // Handle process exit
    _process.exitCode.then((exitCode) {
      _logger.debug('Process exited with code: $exitCode');
      _handleStreamClosure();
    });
  }

  void _handleTransportError(dynamic error) {
    _logger.debug('Transport error: $error');
    if (!_closeCompleter.isCompleted) {
      _closeCompleter.completeError(error);
    }
    _cleanup();
  }

  void _handleStreamClosure() {
    _logger.debug('Handling stream closure');
    if (!_closeCompleter.isCompleted) {
      _closeCompleter.complete();
    }
    // Let stderr drain: `exitCode`/stdout EOF commonly fire before the last
    // buffered stderr lines are decoded, and a startup crash's real cause is
    // only on stderr.
    _cleanup(drainStderr: true);
  }

  void _appendStderr(String chunk) {
    if (chunk.isEmpty) return;
    _stderrTail += chunk;
    if (_stderrTail.length > _maxStderrChars) {
      _stderrTail = _stderrTail.substring(
        _stderrTail.length - _maxStderrChars,
      );
    }
  }

  void _cleanup({bool drainStderr = false}) {
    if (_cleanedUp) return;
    _cleanedUp = true;

    // Cancel protocol subscriptions (stdout) always. stderr is handled below
    // because a natural exit should flush it before cancellation.
    for (var subscription in _processSubscriptions) {
      try {
        subscription.cancel();
      } catch (_) {}
    }
    _processSubscriptions.clear();

    if (!_messageController.isClosed) {
      _messageController.close();
    }

    // Close stdin first so a healthy child can exit on EOF by itself.
    try {
      _process.stdin.close();
    } catch (_) {}

    final stderrSubscription = _stderrSubscription;
    _stderrDrainTimer?.cancel();
    _stderrDrainTimer = null;
    if (drainStderr && stderrSubscription != null) {
      // Bounded drain: a detached grandchild could keep the pipe open after
      // the tree kill; never leak the subscription (or this timer) forever.
      _stderrDrainTimer = Timer(const Duration(seconds: 2), () {
        _stderrDrainTimer = null;
        if (identical(_stderrSubscription, stderrSubscription)) {
          try {
            stderrSubscription.cancel();
          } catch (_) {}
          _stderrSubscription = null;
        }
      });
    } else {
      try {
        stderrSubscription?.cancel();
      } catch (_) {}
      _stderrSubscription = null;
    }

    // Let the owner terminate the whole tree (Windows Job Object /
    // taskkill /T, POSIX pkill -P). The callback must finish its tree sweep
    // BEFORE the direct child dies: once the parent exits, POSIX children
    // reparent and Windows `/T` can no longer find the pid.
    final onTerminate = _onProcessTerminate;
    var killDeferred = false;
    if (onTerminate != null) {
      try {
        final result = onTerminate(_process.pid);
        if (result is Future) {
          killDeferred = true;
          var completed = false;
          // Safety net: even if the callback future never completes (a hung
          // taskkill/pkill on a wedged OS), the direct child must not survive.
          final fallback = Timer(const Duration(seconds: 5), () {
            if (!completed) _killDirectChild();
          });
          unawaited(
            result.whenComplete(() {
              completed = true;
              fallback.cancel();
              _killDirectChild();
            }).catchError((Object _) {}),
          );
        }
      } catch (e) {
        _logger.debug('onProcessTerminate callback failed: $e');
      }
    }

    if (!killDeferred) _killDirectChild();
  }

  /// Last-resort kill of the direct child (the callback owns the tree sweep).
  void _killDirectChild() {
    try {
      _process.kill();
    } catch (e) {
      _logger.debug('Error killing process: $e');
    }
  }

  @override
  Stream<dynamic> get onMessage => _messageController.stream;

  @override
  Future<void> get onClose => _closeCompleter.future;

  // Add message to queue and process it
  @override
  void send(dynamic message) {
    try {
      final jsonMessage = jsonEncode(message);
      _logger.debug('Queueing message: $jsonMessage');

      // Add message to queue
      _messageQueue.add(jsonMessage);

      // Start processing queue if not already doing so
      _processMessageQueue();
    } catch (e) {
      _logger.debug('Error encoding message: $e');
      _logger.debug('Original message: $message');
      rethrow;
    }
  }

  // Process messages in queue one at a time
  void _processMessageQueue() {
    if (_isSending || _messageQueue.isEmpty) {
      return;
    }

    _isSending = true;

    // Process all messages in queue
    _sendNextMessage();
  }

  void _sendNextMessage() {
    if (_messageQueue.isEmpty) {
      _isSending = false;
      return;
    }

    final message = _messageQueue.removeFirst();

    try {
      _logger.debug('Sending message: $message');
      _process.stdin.writeln(message);

      // Use Timer to give stdin a chance to process
      Timer(Duration(milliseconds: 10), () {
        _logger.debug('Message sent successfully');
        _sendNextMessage();
      });
    } catch (e) {
      _logger.debug('Error sending message: $e');
      _isSending = false;
      throw Exception('Failed to write to process stdin: $e');
    }
  }

  @override
  void close() {
    _logger.debug('Closing StdioClientTransport');
    if (!_closeCompleter.isCompleted) {
      _closeCompleter.complete();
    }
    _cleanup();
  }
}

/// Transport implementation using Server-Sent Events (SSE) over HTTP
class SseClientTransport implements ClientTransport {
  final String serverUrl;
  final Map<String, String>? headers;
  final _messageController = StreamController<dynamic>.broadcast();
  final _closeCompleter = Completer<void>();
  final EventSource _eventSource = EventSource();
  String? _messageEndpoint;
  StreamSubscription? _subscription;
  bool _isClosed = false;

  // Private constructor
  SseClientTransport._internal({required this.serverUrl, this.headers});

  // Factory method for creation
  static Future<SseClientTransport> create({
    required String serverUrl,
    Map<String, String>? headers,
  }) async {
    final transport = SseClientTransport._internal(
      serverUrl: serverUrl,
      headers: headers,
    );

    try {
      // Generate session ID for MCP standard compliance
      final sessionId = _generateSessionId();
      final sseUrlWithSession =
          serverUrl.contains('?')
              ? '$serverUrl&session_id=$sessionId'
              : '$serverUrl?session_id=$sessionId';

      _logger.debug('SSE URL with session: $sseUrlWithSession');

      // Set up event handlers
      final endpointCompleter = Completer<String>();

      await transport._eventSource.connect(
        sseUrlWithSession,
        headers: headers,
        onMessage: (data) {
          // This is crucial - forward messages to the controller
          if (data is Map &&
              data.containsKey('jsonrpc') &&
              data.containsKey('id') &&
              !transport._messageController.isClosed) {
            _logger.debug('Forwarding JSON-RPC response: $data');
            transport._messageController.add(data);
          } else if (!transport._messageController.isClosed) {
            transport._messageController.add(data);
          }
        },
        onError: (e) {
          _logger.debug('SSE error: $e');
          if (!endpointCompleter.isCompleted) {
            endpointCompleter.completeError(e);
          }
          transport._handleError(e);
        },
        onEndpoint: (endpoint) {
          _logger.debug('Received endpoint from SSE: $endpoint');
          if (!endpointCompleter.isCompleted && endpoint != null) {
            endpointCompleter.complete(endpoint);
          }
        },
      );

      // Wait for endpoint
      final endpointPath = await endpointCompleter.future.timeout(
        Duration(seconds: 10),
        onTimeout: () => throw McpError('Timed out waiting for endpoint'),
      );

      // Set up message endpoint following MCP standard
      transport._messageEndpoint =
          endpointPath.startsWith('http')
              ? endpointPath
              : transport._constructEndpointUrl(
                Uri.parse(serverUrl),
                endpointPath,
              );
      _logger.debug(
        'Transport ready with MCP standard endpoint: ${transport._messageEndpoint}',
      );

      return transport;
    } catch (e) {
      transport.close();
      throw McpError('Failed to establish SSE connection: $e');
    }
  }

  // Helper method to construct endpoint URL
  String _constructEndpointUrl(Uri baseUrl, String endpointPath) {
    try {
      final Uri endpointUri;
      if (endpointPath.contains('?')) {
        final parts = endpointPath.split('?');
        endpointUri = Uri(
          path: parts[0],
          query: parts.length > 1 ? parts[1] : null,
        );
      } else {
        endpointUri = Uri(path: endpointPath);
      }

      return Uri(
        scheme: baseUrl.scheme,
        host: baseUrl.host,
        port: baseUrl.port,
        path: endpointUri.path,
        query: endpointUri.query,
      ).toString();
    } catch (e) {
      _logger.debug('Error parsing endpoint URL: $e');
      // Fallback to simple concatenation
      return '${baseUrl.origin}$endpointPath';
    }
  }

  void _handleError(dynamic error) {
    if (!_closeCompleter.isCompleted) {
      _closeCompleter.completeError(error);
    }
  }

  // Standard interface methods
  @override
  Stream<dynamic> get onMessage => _messageController.stream;

  @override
  Future<void> get onClose => _closeCompleter.future;

  @override
  void send(dynamic message) async {
    if (_isClosed) {
      _logger.debug('Attempted to send on closed transport');
      return;
    }

    if (_messageEndpoint == null) {
      throw McpError(
        'Cannot send message: SSE connection not fully established',
      );
    }

    try {
      final jsonMessage = jsonEncode(message);
      _logger.debug('Sending message: $jsonMessage');

      final url = Uri.parse(_messageEndpoint!);
      final client = HttpClient();
      final request = await client.postUrl(url);

      // Set headers
      request.headers.contentType = ContentType.json;
      if (headers != null) {
        headers!.forEach((name, value) {
          request.headers.add(name, value);
        });
      }

      // Send the request
      request.write(jsonMessage);
      final response = await request.close();

      // Check for successful delivery (200 OK or 202 Accepted)
      if (response.statusCode == 200 || response.statusCode == 202) {
        final responseBody = await response.transform(utf8.decoder).join();
        _logger.debug(
          'Message delivery confirmation (${response.statusCode}): $responseBody',
        );
        // Don't forward this to message controller, actual response comes via SSE
      } else {
        final responseBody = await response.transform(utf8.decoder).join();
        _logger.debug('Error response: $responseBody');
        throw McpError('Error sending message: ${response.statusCode}');
      }

      // Close the HTTP client
      client.close();
      _logger.debug('Message sent successfully');
    } catch (e) {
      _logger.debug('Error sending message: $e');
      rethrow;
    }
  }

  @override
  void close() {
    if (_isClosed) return;
    _isClosed = true;

    _logger.debug('Closing SseClientTransport');
    _subscription?.cancel();
    _eventSource.close();
    if (!_messageController.isClosed) {
      _messageController.close();
    }
    if (!_closeCompleter.isCompleted) {
      _closeCompleter.complete();
    }
  }

  // Generate a session ID for MCP protocol
  static String _generateSessionId() {
    final timestamp = DateTime.now().millisecondsSinceEpoch;
    final random = (timestamp % 100000).toString().padLeft(5, '0');
    return '${timestamp.toRadixString(16)}$random';
  }
}
