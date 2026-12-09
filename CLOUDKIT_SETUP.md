# みんなの動画掲示板（CloudKit）設定手順書

PIXEL SKY のアプリ版だけにある「🌐 掲示板」（撮影モードで作った動画を投稿・閲覧・いいね・ランキング・通報）を動かすための設定手順です。
サーバーは Apple の **CloudKit 公開データベース**を使います。自前サーバー・月額費用は不要です（無料枠内で十分）。

- アプリ側：`docs/index.html`（`cbOpen` / `cbPostOpen` など）＋ `native/ios/Sources/PixskyNativePlugin/PixskyCloud.swift`
- 閲覧・投稿には利用者の **iCloud サインイン**が必要（Apple ID がそのまま匿名の投稿者 ID になる。メールアドレス等は開発者に渡らない）
- Web 版には掲示板ボタンは出ません（ブラウザで見た目だけ確認したい時は `index.html?cbmock`）

---

## 0. 前提

- Apple Developer Program 登録済み
- App ID（Bundle ID）が決まっている（`capacitor.config.json` の `appId`。現在は仮の `com.example.pixelsky` なので本番の ID に変える）
- `npx cap add ios` → `scripts/ios-setup.sh` を実行済み（下の 2. で再実行する）

## 1. Apple Developer サイトで iCloud を有効にする

1. https://developer.apple.com/account → **Certificates, Identifiers & Profiles** → **Identifiers**
2. 左上の「＋」→ **iCloud Containers** → Description「PIXEL SKY」、Identifier **`iCloud.<バンドルID>`**（例 `iCloud.com.yourname.pixelsky`）で登録
3. **Identifiers** → アプリの App ID を開く → **iCloud** にチェック →「Include CloudKit support」を選ぶ → **Edit** で 2. のコンテナを選んで保存
4. App ID の設定を変えたので **Provisioning Profile を作り直す**（Codemagic の自動署名なら次のビルドで自動更新）

## 2. アプリの権限（entitlements）を入れる

`scripts/ios-setup.sh` が自動で書き込みます。

```bash
# コンテナ ID が「iCloud.<バンドルID>」なら何も指定しなくてよい
bash scripts/ios-setup.sh
# 別の名前にしたときだけ
CLOUDKIT_CONTAINER=iCloud.com.yourname.pixelsky.board bash scripts/ios-setup.sh
```

書き込まれる内容：

- `App/App.entitlements`
  - `com.apple.developer.icloud-container-identifiers` = コンテナ ID
  - `com.apple.developer.icloud-services` = `CloudKit`
- `App/Info.plist` の `PixskyCloudContainer` = コンテナ ID（Swift 側はこれを読んで接続先を決める）

Xcode で開いた場合は **Signing & Capabilities** に「iCloud（CloudKit・コンテナにチェック）」が表示されていれば OK。

## 3. CloudKit Console でデータの形を作る

https://icloud.developer.apple.com → **CloudKit Console** → コンテナを選ぶ → **Development** 環境で作業します。

### 3-1. レコード型（Schema → Record Types →「＋」）

| レコード型 | フィールド名 | 型 | 用途 |
|---|---|---|---|
| **Clip** | `video` | Asset | 動画本体（mp4） |
| | `ext` | String | 拡張子 |
| | `title` | String | タイトル（24文字まで） |
| | `codename` | String | コードネーム（12文字まで） |
| | `duration` | Double | 秒数 |
| | `author` | String | 投稿者（iCloud ユーザーの recordName） |
| **ClipStat** | `clip` | String | Clip の recordName |
| | `title` / `codename` | String | 一覧表示用の写し |
| | `duration` | Double | |
| | `thumb` | Asset | サムネイル（320px の JPEG） |
| | `likes` | Int(64) | いいね数 |
| | `reports` | Int(64) | 通報した人数 |
| | `hidden` | Int(64) | 1 = 非表示（通報6人で自動、または手動） |
| | `created` | Date/Time | 投稿日時（新着順に使う） |
| | `author` | String | 投稿者 |
| **Like** | `clip` | String | どの動画へのいいねか（recordName が `like_<clip>_<user>` なので1人1回） |
| **Report** | `clip` | String | どの動画への通報か（recordName が `rep_<clip>_<user>` なので1人1回） |
| | `reason` | String | inapp / spam / personal / other |

> 開発環境では、アプリから最初に保存した時に型が自動で作られる（Just-in-Time スキーマ）ので、手で作らずにテスト投稿してから足りない設定を足す方法でも構いません。

### 3-2. インデックス（Schema → Indexes）

| レコード型 | フィールド | 種類 | 理由 |
|---|---|---|---|
| ClipStat | `recordName` | QUERYABLE | Console で一覧を見るため |
| ClipStat | `hidden` | QUERYABLE | 非表示を除外して一覧 |
| ClipStat | `author` | QUERYABLE | 「自分の投稿」タブ |
| ClipStat | `created` | SORTABLE | 新着順 |
| ClipStat | `likes` | SORTABLE | いいね順（ランキング） |
| ClipStat | `reports` | SORTABLE | 通報の多い順に見回るため（管理用） |
| Report | `clip` | QUERYABLE | 管理用（どの動画に何件の通報か） |

### 3-3. 権限（Schema → Security Roles）

既定では「作った人だけが書き換えられる」。いいね数・通報数は**他人が数字を増やす**ので、ClipStat だけ書き込みを広げます。

| レコード型 | World | Authenticated | Creator |
|---|---|---|---|
| Clip | Read | Create, Read | Read, Write |
| **ClipStat** | Read | Create, Read, **Write** | Read, Write |
| Like | Read | Create, Read | Read, Write |
| Report | なし | Create | Read, Write |

- ClipStat の「Authenticated に Write」は、iCloud サインイン中の利用者なら誰でも数字を書き換えられるという意味です。アプリ以外から悪用されるリスクは小さいですが、ゼロではないので **4. の見回り**で補います。
- 動画本体（Clip）は投稿者しか消せません。

### 3-4. 本番環境へ反映（App Store 提出前に必須）

**Schema → Deploy Schema Changes…** で Development の設定を **Production** に反映します。
TestFlight / App Store 版は Production を使うので、これを忘れると掲示板が空・投稿失敗になります。インデックスや権限を変えたら毎回 Deploy します。

## 4. 運営（見回り）の方法

すべて CloudKit Console の **Data → Records**（環境は Production）で行います。

- **通報の多い動画を見る**：Database = Public、Record Type = ClipStat、Sort = `reports` 降順
- **手動で非表示**：その ClipStat を開き `hidden` を 1 にして Save（元に戻すなら 0）
- **完全に削除**：ClipStat と、`clip` に書かれた recordName の Clip を両方 Delete
- **通報理由を見る**：Record Type = Report、Filter `clip` = 対象の recordName
- **悪質な投稿者**：ClipStat を `author` で絞り込んで一括で非表示・削除
- 通報が **6人**に達すると、アプリが自動で `hidden = 1` にして一覧から外します（人数は `PixskyCloud.swift` の `REPORT_LIMIT` と `docs/index.html` の `CBD.REP`）
- 利用者が個別に「🚫 ブロック」した相手は、その端末にだけ保存され、一覧に出なくなります

> App Store 審査ガイドライン 1.2（ユーザー生成コンテンツ）で求められる「不適切語フィルター・通報・ブロック・問い合わせ先・利用ルールへの同意」はアプリに実装済みです。通報への対応は **24 時間以内を目安**に行うと審査で説明しやすくなります。

## 5. 動作確認（TestFlight）

1. 端末の「設定」で iCloud にサインインしておく
2. 撮影モード → リプレイ → 🎥 動画書き出し → 完了画面の「🌐 みんなの掲示板に投稿」
3. タイトル・コードネームを入れ、ルールに同意して投稿
4. メニュー下段の「🌐 掲示板」→ 新着に出る → 再生・いいね（数が増える）
5. 別の Apple ID の端末で：いいね、通報、ブロック
6. CloudKit Console（Development）で Clip / ClipStat / Like / Report が作られていることを確認
7. 3-4 の Deploy をしてから、TestFlight（Production）でもう一度 2〜4 を確認

うまくいかない時：

| 表示 | 原因と対処 |
|---|---|
| iCloud にサインインしてください | 端末が iCloud 未サインイン、または「設定 → Apple ID → iCloud → iCloud Drive」がオフ |
| エラー (permission) | 3-3 の権限が Production に反映されていない → Deploy |
| エラー (ck12) など／一覧が空 | 3-2 のインデックス不足（特に `hidden` QUERYABLE・`created`/`likes` SORTABLE）→ 追加して Deploy |
| 投稿に失敗する | entitlements のコンテナ ID と Console のコンテナ ID が違う（Info.plist の `PixskyCloudContainer` を確認） |

## 6. 料金・容量の目安

CloudKit 公開 DB はアプリの利用者数に応じて無料枠が増えます（アセット容量・転送量・リクエスト数）。動画は 1 本あたり数 MB〜十数 MB（いまの撮影モードは最大約10秒の場面を書き出し・約 6Mbps）なので、小規模な配信なら無料枠に収まる見込みです。容量が気になってきたら、古い・いいねの少ない投稿を Console から削除してください。

## 7. 提出時に更新するもの（済／要対応）

- [x] プライバシーポリシー（`docs/privacy.html`）に「掲示板への投稿」の項を追加
- [x] サポートページ（`docs/support.html`）に投稿ルール・通報・削除依頼の窓口を追加
- [ ] App Store Connect の **App のプライバシー**：「ユーザーコンテンツ → 写真またはビデオ」「その他のユーザーコンテンツ（タイトル・コードネーム）」を **収集する／ユーザーに紐付けない／トラッキングに使わない／用途：App の機能** に変更。「識別子 → ユーザー ID」も同様に追加（iCloud の匿名 ID）
- [ ] 審査メモに「掲示板は iCloud アカウントで利用。不適切語フィルター・通報（6人で自動非表示）・ブロック・24時間以内の対応体制あり」と記載
- [ ] 年齢区分の質問で「ユーザー生成コンテンツ」に該当と回答
