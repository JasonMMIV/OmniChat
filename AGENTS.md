# OmniChat 專案規則

## 計畫文件僅限本機（local-only）

- 檔名含「計畫」或 `plan` 的 Markdown 文件，一律視為本機工作文件。
- 不得對這類文件執行 `git add`、commit、push，也不得包含在 PR 中。
- 不得使用 `git add -f`、`git commit --no-verify` 或 `git push --no-verify` 繞過此規則。
- 若計畫文件已被 Git 追蹤，移除方式為 `git rm --cached "<file>"`，保留本機檔案。
- 對外文件（例如 `README.md`、`docs/`、隱私政策）不受此限；若要公開計畫內容，應改寫為正式文件並先確認。

## 啟用防護 hooks

`.gitignore` 已忽略 `*計畫*.md`；`.githooks/` 另提供 pre-commit 與 pre-push 防護。首次 clone 後請執行：

```sh
git config core.hooksPath .githooks
```

hooks 會阻擋任何名稱含「計畫」或 `plan` 的 Markdown 文件被提交或推送。
