// Message ids belonging to video generation turns.
//
// A video turn is the assistant message that owns a `video_generation` part
// plus the user prompt message recorded in its metadata. Text-model context
// projections exclude both ids as one unit.

class VideoTurnMessageIds {
  const VideoTurnMessageIds({
    this.assistantMessageIds = const <String>{},
    this.userMessageIds = const <String>{},
  });

  final Set<String> assistantMessageIds;
  final Set<String> userMessageIds;

  static const VideoTurnMessageIds empty = VideoTurnMessageIds();

  bool get isEmpty => assistantMessageIds.isEmpty && userMessageIds.isEmpty;

  Set<String> get allIds => <String>{...assistantMessageIds, ...userMessageIds};
}
