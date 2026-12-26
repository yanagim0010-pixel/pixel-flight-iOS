# PIXEL SKY — iOS アプリ化の手順書

このフォルダは、ゲーム（`docs/index.html`）を iOS アプリに包むための一式です。
**Mac は不要**です。クラウドの Mac（Codemagic）でアプリを組み立て、TestFlight 経由で自分の iPhone に入れて確認します。

```
pixelsky-ios/
├─ docs/index.html          ゲーム本体（オフラインで動く。絵と勲章は下の2つも使う）
├─ docs/medals3d.js         勲章・トロフィーの立体データ
├─ docs/rs/                 リザルト画面の素材（紙・革・木・字体）
├─ docs/privacy.html        プライバシーポリシー（日・英。審査で URL を使う）
├─ docs/support.html        サポートページ（日・英。審査で URL を使う）
├─ native/                 自作プラグイン（振動・セーブ二重保存・Game Center・課金）
├─ scripts/ios-setup.sh    iOS プロジェクトの設定（Game Center権限・全画面・アイコン等）
├─ assets/                 アイコン・起動画面・実績画像（差し替え可）
├─ store/                  App Store の掲載文（listing.md）と審査用スクリーンショット
├─ capacitor.config.json   アプリ名・バンドルID
└─ codemagic.yaml          クラウドビルドの設定
```

---

> **2026-12-08 更新（ゲーム v20.1）**　ゲームは GitHub Pages（https://yanagim0010-pixel.github.io/pixel-flight-iOS/）で更新を重ねてきた最新版がこのリポジトリの `docs/index.html` に入っています。
> main に push すると Web 版がすぐ更新され、Codemagic でビルドするとその時点の `docs/index.html` がアプリに入ります。

### 現在の状態（チェックリスト）
- [x] ゲーム本体・ネイティブ連携（振動・セーブ二重保存・Game Center・課金・写真保存）
- [x] プライバシーポリシー／サポートページ（`docs/privacy.html` / `docs/support.html`）
- [x] アプリ版ではデバッグコードを無効化（コード入力欄も非表示）
- [ ] バンドルIDの決定と書き換え（手順0）← 今は仮の `com.example.pixelsky`
- [ ] Apple Developer Program 登録・App Store Connect の準備（手順1〜2）
- [ ] Codemagic の設定とビルド（手順4）→ TestFlight で確認（手順5）
- [ ] 審査提出（手順6）
- [x] iPad 対応する／Web 版は身内向けにそのまま残す（決定済み）

## 0. 最初に決めること：バンドルID
アプリを区別する世界で一つの名前です。例：`jp.あなたの名前.pixelsky`（英小文字・数字・ドット）。
次の **2か所** を同じ値に書き換えます。
- `capacitor.config.json` の `appId`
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

**リーダーボード**（すべて「クラシック」・「最高スコア」）

| ID | 日本語名 | 英語名 | 形式 | 並び順 |
|---|---|---|---|---|
| `pixsky.lb.normal_wave` | ノーマル 到達WAVE | Normal — Wave Reached | 整数 | 高い順 |
| `pixsky.lb.normal_score` | ノーマル スコア | Normal — Score | 整数 | 高い順 |
| `pixsky.lb.sd_kills` | サドンデス 撃墜数 | Sudden Death — Kills | 整数 | 高い順 |
| `pixsky.lb.sd_score` | サドンデス スコア | Sudden Death — Score | 整数 | 高い順 |
| `pixsky.lb.adv_time` | 敵基地強襲 残り時間 | Base Strike — Time Left | 整数（単位：秒） | 高い順 |
| `pixsky.lb.duel_time` | VS ACE 最速撃墜 | VS ACE — Fastest Kill | 経過時間（秒） | 低い順 |
| `pixsky.lb.fort_time` | 要塞攻略 最速撃破 | Fortress — Fastest Clear | 経過時間（秒） | 低い順 |
| `pixsky.lb.naval_score` | 大規模海戦 スコア | Naval Battle — Score | 整数 | 高い順 |
| `pixsky.lb.brush_time` | ボスラッシュ 最速クリア | Boss Rush — Fastest Clear | 経過時間（秒） | 低い順 |

**実績**（合計 1000 / 1000 ポイント。画像は `assets/achievements/` の同名ファイル）

| ID | 日本語名 | 英語名 | 説明（日 / 英） | ポイント |
|---|---|---|---|---|
| `pixsky.ach.tutorial` | 訓練修了 | Flight School | チュートリアルを完了 / Finish the tutorial | 20 |
| `pixsky.ach.kill1` | 初撃墜 | First Blood | 敵機を初めて撃墜 / Shoot down your first enemy | 20 |
| `pixsky.ach.kill100` | 百機撃墜 | Centurion | 累計100機撃墜 / 100 total kills | 35 |
| `pixsky.ach.kill1000` | 千機撃墜 | Sky Reaper | 累計1000機撃墜 / 1,000 total kills | 50 |
| `pixsky.ach.wave5` | 中堅パイロット | Seasoned Pilot | ノーマルでWAVE 5到達 / Reach WAVE 5 in Normal | 20 |
| `pixsky.ach.wave10` | 全WAVE制覇 | Sky Champion | ノーマルで全10WAVEクリア / Clear all 10 waves in Normal | 50 |
| `pixsky.ach.wave15` | 終わりなき空 | Endless Sky | ノーマルでWAVE 15到達 / Reach WAVE 15 in Normal | 35 |
| `pixsky.ach.sd30` | サドンデス30 | Survivor | サドンデスで30機撃墜 / 30 kills in Sudden Death | 35 |
| `pixsky.ach.sd100` | 生ける伝説 | Living Legend | サドンデスで100機撃墜 / 100 kills in Sudden Death | 50 |
| `pixsky.ach.carrier` | 空母キラー | Carrier Killer | 大型空母を撃沈 / Sink a supercarrier | 35 |
| `pixsky.ach.battleship` | 戦艦キラー | Battleship Killer | 敵戦艦を撃沈 / Sink a battleship | 35 |
| `pixsky.ach.rtb` | 無事帰還 | Home Safe | 空母へ帰還する / Return to base | 20 |
| `pixsky.ach.skim` | 水切り | Wave Skimmer | 海面で機体を跳ねさせる / Skip off the water | 20 |
| `pixsky.ach.adv` | キャニオンランナー | Canyon Runner | 敵基地強襲をクリア / Clear Base Strike | 35 |
| `pixsky.ach.duel` | エース撃墜 | Ace Slayer | VS ACEで勝利 / Win VS ACE | 35 |
| `pixsky.ach.duel70` | 完全勝利 | Flawless Duel | VS ACEで機体70%以上を残して勝利 / Win VS ACE with 70%+ hull | 50 |
| `pixsky.ach.fort` | 要塞陥落 | Fortress Breaker | 要塞攻略をクリア / Clear Fortress Assault | 35 |
| `pixsky.ach.fort4` | 電撃戦 | Blitz | 要塞攻略を4分以内にクリア / Clear Fortress Assault within 4 min | 50 |
| `pixsky.ach.naval` | 海戦の覇者 | Admiral | 大規模海戦で勝利 / Win the Naval Battle | 35 |
| `pixsky.ach.naval5` | 撃沈王 | Ship Hunter | 大規模海戦で自機5隻以上撃沈して勝利 / Win the Naval Battle sinking 5+ ships yourself | 50 |
| `pixsky.ach.torp` | 直撃 | Direct Hit | 魚雷を直撃させる / Land a direct torpedo hit | 35 |
| `pixsky.ach.gacha` | 初ガチャ | First Pull | ガチャを初めて引く / Pull the gacha for the first time | 20 |
| `pixsky.ach.star5` | ★5獲得 | Jackpot | ★5を手に入れる / Get a ★5 | 50 |
| `pixsky.ach.maxup` | フルチューン | Fully Tuned | 全ての強化をMAXに / Max out every upgrade | 50 |
| `pixsky.ach.secret` | 成層圏へ | Edge of Space | 隠しステージを解放 / Unlock the secret stage | 50 |
| `pixsky.ach.mmkill` | ひと休みの一撃 | Coffee Break Kill | メインメニューで敵機を撃墜 / Shoot down an enemy on the main menu | 20 |
| `pixsky.ach.mmace` | 背景の亡霊を討つ | Backdrop Ace | メインメニューでBANSHEEを撃墜 / Shoot down BANSHEE on the main menu | 30 |
| `pixsky.ach.mmgold` | 黄金の翼 | Golden Wing | メインメニューで黄金機《AURUM》を撃墜 / Shoot down the golden 《AURUM》 on the main menu | 30 |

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
- ミッション4種に 🔒 製品版 が付き、購入画面が出る（TestFlight ではテスト購入で無料）。「購入を復元」も試す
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
| App のプライバシー | 「データの収集なし」（Game Center と課金は Apple が処理し、ゲーム側は何も送信しない） |
| 年齢制限：暴力 | 「カートゥーンまたはファンタジーの暴力」＝頻繁（戦闘機・艦船を撃墜するドット絵の戦闘。流血・人体の描写なし） |
| 年齢制限：ランダム型アイテム | 「はい」（スキンガチャ。クレジットは課金で購入できる。提供割合と天井80回はゲーム内で表示） |
| 暗号化 | 使用なし（ios-setup.sh で ITSAppUsesNonExemptEncryption = NO を設定済み） |

- サポートページのお問い合わせ先は GitHub Issues です。リポジトリを非公開にすると見られなくなるので、その場合はメールアドレスなど別の窓口に書き換えてください。
- **iPad について**：iPhone と iPad の両方に対応（ios-setup.sh で TARGETED_DEVICE_FAMILY = 1,2、iPad は4方向の回転を許可）。審査用スクリーンショットと掲載文の下書きは `store/`（listing.md と screenshots/）。
- **機体名**：スキンの表示名は架空の名前（《WARPIG》《ALLEYCAT》《SPECTER》など）と、歴史上の機体（零式艦戦・九七式戦）なので、商標の心配は小さいです。見た目は実在機がモチーフです。

---

### ゲーム側の動作メモ
- ブラウザ（GitHub Pages）で開いた場合は **制限なし**（課金・ロックなし）、Game Center 部分は自己ベスト表示のみ。
  ストア版を出したら、Web 版は非公開にするか、体験版にするか、そのままにするかを決めてください。
- iOS アプリでは無料で遊べるのは ノーマル／サドンデス／フリー飛行／チュートリアル（初回起動イベントを含む）。
  製品版で ミッション4種（敵基地強襲・要塞攻略・VS ACE・大規模海戦）とスキンガチャが解放されます。
- ミッションは開始前に「出撃準備」画面（強化段階・スキンの選択、その場での強化購入）。VS ACE と大規模海戦は一部の強化・スキンが固定です。
- アプリ版ではデバッグコード（全解放）を受け付けず、コード入力欄も表示しません（Web 版では従来どおり使えます）。
- 言語は端末の言語設定で自動判定（日本語以外は英語）。タイトル画面の 🌐 ボタンで切替可。
- セーブはアプリ内の保存領域にも二重に保存され、WebView のデータが消えても自動で復元します。
