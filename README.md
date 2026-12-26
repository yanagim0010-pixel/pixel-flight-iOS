# PIXEL SKY — iOS・Android アプリ化の手順書

このフォルダは、ゲーム（`docs/index.html`）を iPhone・iPad・Android のアプリに包むための一式です。
**Mac も Android Studio も不要**です。組み立てはクラウド（Codemagic と GitHub Actions）で行います。

```
├─ docs/index.html          ゲーム本体（オフラインで動く。絵と勲章は下の2つも使う）
├─ docs/medals3d.js         勲章・トロフィーの立体データ
├─ docs/rs/ audio/          素材（紙・革・木・字体・写真）と効果音
├─ docs/privacy.html        プライバシーポリシー（日・英。審査で URL を使う）
├─ docs/support.html        サポートページ（日・英。審査で URL を使う）
├─ native/ios               自作プラグイン（振動・セーブ二重保存・Game Center・課金・写真・動画掲示板）
├─ native/android           自作プラグイン（振動・セーブ二重保存・Google Play 課金・写真と動画の保存・共有）
├─ scripts/ios-setup.sh     iOS プロジェクトの設定（Game Center 権限・全画面・アイコン等）
├─ scripts/android-setup.sh Android プロジェクトの設定（全画面・アイコン・起動画面・戻るボタン・署名）
├─ assets/                  アイコン・起動画面・実績画像・Android 用の画像一式
├─ store/                   掲載文（listing.md）・スクリーンショット・画像・Game Center の登録表（gamecenter.md）
├─ capacitor.config.json    アプリ名・アプリID
├─ codemagic.yaml           本番用の組み立て（TestFlight／Google Play へ送る）
└─ .github/workflows/       組み立ての確認（署名なし。Android の試用 APK も作る）
```

---

### 現在の状態（2026-12-27）
- [x] ゲーム本体・ネイティブ連携（振動・セーブ二重保存・Game Center・課金・写真保存）
- [x] **iOS：クラウドで組み立て成功**（Xcode 26.6・署名なし）。シミュレータで起動
- [x] **Android：クラウドで組み立て成功**（対象 API 36・Billing 8）。仮想端末で起動し、ゲームの冒頭まで動作
- [x] アイコン・起動画面・実績画像46枚・掲載文（日英）・スクリーンショット（iPhone／iPad／Google Play 各8枚×日英）・PV
- [x] プライバシーポリシー／サポートページ（iOS・Android 両対応）
- [ ] アプリIDの決定と書き換え（手順0）← 今は仮の `com.example.pixelsky`
- [ ] Apple Developer Program 登録・App Store Connect の準備（手順1〜2）
- [ ] Google Play Console の登録（手順7）
- [ ] Codemagic の設定とビルド（手順4）→ 実機で確認（手順5）
- [ ] 審査提出（手順6・8）

### すぐ試せる：Android の試用版
GitHub の **Actions** →「App check」→ いちばん上の実行 → 下の **Artifacts** にある `PIXEL_SKY_debug_apk` をダウンロードし、中の APK を Android 端末で開くと入ります（課金は動きません）。

## 0. 最初に決めること：バンドルID
アプリを区別する世界で一つの名前です。例：`jp.あなたの名前.pixelsky`（英小文字・数字・ドット）。
次の **2か所** を同じ値に書き換えます。
- `capacitor.config.json` の `appId`（iOS・Android 共通）
- `codemagic.yaml` の `bundle_identifier`

## 1. Apple Developer Program に登録
https://developer.apple.com/programs/ から個人で登録（年会費）。承認まで数日かかることがあります。

## 2. App Store Connect の準備
https://appstoreconnect.apple.com/

1. **契約・税金・口座**：「ビジネス」から *有料App契約* に同意し、税務情報と振込口座を登録（これが無いと課金が動きません）。
2. **App ID**：developer.apple.com →「Certificates, Identifiers & Profiles」→ Identifiers → ＋ → App IDs。
   手順0のバンドルIDで作成し、Capabilities の **Game Center** と **In-App Purchase** にチェック。
3. **アプリを新規作成**：「マイApp」→ ＋ → 新規App。プラットフォーム iOS、名前「PIXEL SKY」、言語 日本語、手順0のバンドルID。
   作成後、「App情報」にある **Apple ID（数字）** を `codemagic.yaml` の `APP_STORE_APPLE_ID` に書きます。
4. **App内課金**（アプリ →「収益化」→ App内課金）

| 製品ID | 種類 | 参照名 | 価格 | 表示名（日 / 英） |
|---|---|---|---|---|
| `pixsky.full` | 非消耗型 | 製品版 | ¥600 | 製品版 / Full Version |
| `pixsky.cr10` | 消耗型 | クレジット10連分 | ¥600 | 27,000 クレジット / 27,000 Credits |

   審査用スクリーンショット（購入画面のスクショ）も各1枚必要です。

5. **Game Center**（アプリ →「サービス」→ Game Center）
   登録する内容は [`store/gamecenter.md`](store/gamecenter.md) にまとめてあります（ランキング9種・実績46種・合計1000ポイント）。画像は `assets/achievements/`。

> **動画掲示板を外して出す場合**：`codemagic.yaml` の `PIXSKY_BOARD` を `"0"` にします。iCloud の設定（`CLOUDKIT_SETUP.md`）が不要になり、アプリの掲示板ボタンも出なくなります。

## 3. GitHub にアップロード
このフォルダ一式を GitHub の新しいリポジトリ（非公開で可）にアップロードします。
ゲームを更新したときは `docs/index.html` を差し替えるだけです。

## 4. Codemagic の設定（無料枠：毎月500分）
1. https://codemagic.io/ に GitHub アカウントでサインアップし、手順3のリポジトリを追加。
2. **App Store Connect API キー**を作成：App Store Connect →「ユーザとアクセス」→「統合」→ App Store Connect API → キーを生成（アクセス：App Manager）。
   `.p8` ファイル・Issuer ID・Key ID を控えます。
3. Codemagic → Teams（個人設定）→ Integrations → **Developer Portal** で上のキーを登録。名前は **`PIXELSKY_ASC_KEY`** にします（`codemagic.yaml` と一致させる）。
4. Codemagic → Code signing identities：
   - iOS certificates →「Generate certificate」（種類：Apple Distribution）
   - iOS provisioning profiles →「Fetch profiles」で App Store 用プロファイルを取得（無ければ developer.apple.com で作成）
5. アプリの画面で「Start new build」→ ワークフロー `ios-release` を選んで実行。
   成功すると自動で TestFlight に送られます（初回は処理に10〜30分）。

## 5. iPhone で確認（TestFlight）
App Store から「TestFlight」アプリを入れ、App Store Connect の「TestFlight」タブで自分をテスターに追加。
確認ポイント：
- 起動時に Game Center のサインイン表示が出る
- メインメニューの 🏆 ランキングで世界ランキングが読み込める
- 敵基地強襲・要塞攻略・ボスラッシュ・大規模海戦に 🔒 製品版 が付き、購入画面が出る（TestFlight ではテスト購入で無料）。「購入を復元」も試す
- スキンガチャが製品版限定になっている。クレジット購入（27,000 CR）がテスト購入で増える
- 振動が出る（設定 → サウンドと触覚 → システムの触覚 がオンのとき）
- アプリを消さずに再起動してもセーブが残る
- 撮影モードで保存した画像が「写真」に入る（初回は許可ダイアログ）
- 重さ・発熱（特に大規模海戦と撮影モード）、消音スイッチ、アプリを裏に回して戻ったときに自動でポーズになるか
- ノッチ／Dynamic Island／ホームバー周りで UI が欠けないか（縦・横）
- その他（コード入力・データリセット）にコード入力欄が出ないこと

## 6. 審査に提出
App Store Connect でスクリーンショット（6.9インチ iPhone 用など）、説明文（日・英）、キーワード、
サポートURL・プライバシーポリシーURL、年齢制限の質問に回答し、
TestFlight で確認したビルドを選んで「審査へ提出」。

| 項目 | 入力する値 |
|---|---|
| サポートURL | https://yanagim0010-pixel.github.io/pixel-flight-iOS/support.html |
| プライバシーポリシーURL | https://yanagim0010-pixel.github.io/pixel-flight-iOS/privacy.html |
| App のプライバシー | 「データの収集なし」（Game Center と課金は Apple が処理。動画掲示板を有効にする場合だけ「ユーザーコンテンツ：写真またはビデオ、その他のユーザーコンテンツ」「識別子：ユーザー ID」を申告。いずれも紐付けなし・トラッキングなし。アプリ側の申告ファイルは `native/ios/PrivacyInfo.xcprivacy`） |
| 年齢制限：暴力 | 「カートゥーンまたはファンタジーの暴力」＝頻繁（戦闘機・艦船を撃墜するドット絵の戦闘。流血・人体の描写なし） |
| 年齢制限：ランダム型アイテム | 「はい」（スキンガチャ。クレジットは課金で購入できる。提供割合と天井50回はゲーム内で表示） |
| 暗号化 | 使用なし（ios-setup.sh で ITSAppUsesNonExemptEncryption = NO を設定済み） |

- サポートページのお問い合わせ先は GitHub Issues です。リポジトリを非公開にすると見られなくなるので、その場合はメールアドレスなど別の窓口に書き換えてください。
- **iPad について**：iPhone と iPad の両方に対応（ios-setup.sh で TARGETED_DEVICE_FAMILY = 1,2、iPad は4方向の回転を許可）。審査用スクリーンショットと掲載文の下書きは `store/`（listing.md と screenshots/）。
- **機体名**：スキンの表示名は架空の名前（《WARPIG》《ALLEYCAT》《SPECTER》など）と、歴史上の機体（零式艦戦・九七式戦）なので、商標の心配は小さいです。見た目は実在機がモチーフです。

## 7. Google Play の準備
1. https://play.google.com/console/ で登録（最初に1回だけ登録料）。個人の新しいアカウントでは、公開の前に**12人以上のテスターが14日間続けて参加するテスト**が必要です（[Google の案内](https://support.google.com/googleplay/android-developer/answer/14151465)）。ここが一番時間のかかる所なので、早めに始めてください。
2. 「アプリを作成」：名前 PIXEL SKY、日本語、ゲーム、無料。
3. **署名の鍵**を作り、Codemagic → Code signing identities → Android keystores に `PIXSKY_KEYSTORE` という名前で登録。鍵とパスワードは失くすと更新できなくなるので、必ず控えを残します（リポジトリには入れない）。
4. **課金**：「収益化」→「アプリ内アイテム」に、iOS と同じ ID で2つ登録：`pixsky.full`（製品版）、`pixsky.cr10`（クレジット 27,000）。
5. **自動アップロード**：Google Cloud でサービスアカウントを作り、JSON キーを Codemagic の環境変数グループ `google_play` に `GCLOUD_SERVICE_ACCOUNT_CREDENTIALS` として登録。Play Console の「ユーザーと権限」でそのアカウントを招待。
6. Codemagic で `android-release` を実行 → 内部テストに下書きとして届きます（1回目だけは、できた `.aab` を Console の画面から手でアップロードする必要があります）。

## 8. Google Play の掲載と申告
- 掲載文・画像：`store/listing.md` の表のとおり。
- データ セーフティ：「データの収集・共有なし」（課金は Google Play が処理。Android 版に動画掲示板はない）。
- コンテンツのレーティング：`store/listing.md` の「年齢制限の質問への答え」のとおり。
- 広告：なし。対象年齢：13歳以上を推奨。
- Android 版は Game Center に当たる機能（Google Play ゲーム）に未対応で、ランキングは自己ベストのみです。

---

### ゲーム側の動作メモ
- ブラウザ（GitHub Pages）で開いた場合は **制限なし**（課金・ロックなし）、Game Center 部分は自己ベスト表示のみ。
  ストア版を出したら、Web 版は非公開にするか、体験版にするか、そのままにするかを決めてください。
- アプリでは無料で遊べるのは ノーマル／サドンデス／フリー飛行／VS ACE（ストーリーで解放）／チュートリアル。
  製品版で 敵基地強襲・要塞攻略・ボスラッシュ・大規模海戦・SKY ROGUE と、スキンガチャが解放されます。
- ミッションは開始前に「出撃準備」画面（強化段階・スキンの選択、その場での強化購入）。VS ACE と大規模海戦は一部の強化・スキンが固定です。
- アプリ版ではデバッグコード（全解放）を受け付けず、コード入力欄も表示しません（Web 版では従来どおり使えます）。
- 言語は端末の言語設定で自動判定（日本語以外は英語）。タイトル画面の 🌐 ボタンで切替可。
- セーブはアプリ内の保存領域にも二重に保存され、WebView のデータが消えても自動で復元します。
