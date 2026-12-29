# Game Center に登録する内容（ゲームの現在の中身から作成：2026-12-27）

App Store Connect →「サービス」→ Game Center に、この表のとおり登録します。ID は1文字でも違うと届きません。

## リーダーボード（9種。すべて「クラシック」・「最高スコア」）

| ID | 日本語名 | 英語名 | 形式 | 並び順 |
|---|---|---|---|---|
| `pixsky.lb.normal_wave` | ノーマル 到達WAVE | Normal — Wave Reached | 整数 | 高い順 |
| `pixsky.lb.normal_score` | ノーマル スコア | Normal — Score | 整数 | 高い順 |
| `pixsky.lb.sd_kills` | サドンデス 撃墜数 | Sudden Death — Kills | 整数 | 高い順 |
| `pixsky.lb.sd_score` | サドンデス スコア | Sudden Death — Score | 整数 | 高い順 |
| `pixsky.lb.adv_time` | 敵基地強襲 残り時間 | Base Strike — Time Left | 整数（単位：秒） | 高い順 |
| `pixsky.lb.duel_time` | VS ACE 最速撃墜 | VS ACE — Fastest Kill | 経過時間（秒） | 低い順 |
| `pixsky.lb.fort_time` | 要塞攻略 最速撃破 | Fortress — Fastest Clear | 経過時間（秒） | 低い順 |
| `pixsky.lb.brush_time` | ボスラッシュ 最速クリア | Boss Rush — Fastest Clear | 経過時間（秒） | 低い順 |
| `pixsky.lb.naval_score` | 大規模海戦 スコア | Naval Battle — Score | 整数 | 高い順 |

## 実績（47種・合計1000ポイント）

- Game Center は「1アプリで合計1000ポイントまで」なので、ゲーム内の表示ポイントとは別に、合計がちょうど1000になるよう割り振ってあります。
- 画像は `assets/achievements/<ID>.png`（512×512）。「獲得前に隠す」はすべて「いいえ」、「複数回獲得」は「いいえ」。
- ★は製品版の作戦で取れるもの。

| ID | 日本語名 | 英語名 | 説明（日） | 説明（英） | ポイント |
|---|---|---|---|---|---|
| `pixsky.ach.tutorial` | 訓練修了 | Flight School | チュートリアルを完了 | Finish the tutorial | 10 |
| `pixsky.ach.kill1` | 初撃墜 | First Blood | 敵機を初めて撃墜 | Shoot down your first enemy | 10 |
| `pixsky.ach.kill100` | 百機撃墜 | Centurion | 累計100機撃墜 | 100 total kills | 20 |
| `pixsky.ach.tank1` | 戦車狩り | Tank Buster | 敵の戦車を初めて撃破 | Destroy your first enemy tank | 15 |
| `pixsky.ach.lrg1` | 巨砲沈黙 | Silence the Big Gun | レールガン《GUNGNIR》を初めて撃破 | Destroy the GUNGNIR railgun for the first time | 30 |
| `pixsky.ach.kill1000` | 千機撃墜 | Sky Reaper | 累計1000機撃墜 | 1,000 total kills | 30 |
| `pixsky.ach.wave5` | 中堅パイロット | Seasoned Pilot | ノーマルでWAVE 5到達 | Reach WAVE 5 in Normal | 10 |
| `pixsky.ach.wave10` | 全WAVE制覇 | Sky Champion | ノーマルで全10WAVEクリア | Clear all 10 waves in Normal | 30 |
| `pixsky.ach.wave15` | 終わりなき空 | Endless Sky | ノーマルでWAVE 15到達 | Reach WAVE 15 in Normal | 20 |
| `pixsky.ach.sd30` | サドンデス30 | Survivor | サドンデスで30機撃墜 | 30 kills in Sudden Death | 20 |
| `pixsky.ach.sd100` | 生ける伝説 | Living Legend | サドンデスで100機撃墜 | 100 kills in Sudden Death | 30 |
| `pixsky.ach.carrier` | 空母キラー | Carrier Killer | 大型空母を撃沈 | Sink a supercarrier | 20 |
| `pixsky.ach.battleship` | 戦艦キラー | Battleship Killer | 敵戦艦を撃沈 | Sink a battleship | 20 |
| `pixsky.ach.rtb` | 無事帰還 | Home Safe | 空母へ帰還する | Return to base | 10 |
| `pixsky.ach.skim` | 水切り | Wave Skimmer | 海面で機体を跳ねさせる | Skip off the water | 10 |
| `pixsky.ach.adv` | キャニオンランナー ★ | Canyon Runner | 敵基地強襲をクリア | Clear Base Strike | 20 |
| `pixsky.ach.duel` | エース撃墜 | Ace Slayer | VS ACEで勝利 | Win VS ACE | 20 |
| `pixsky.ach.duel70` | 完全勝利 | Flawless Duel | VS ACEで機体70%以上を残して勝利 | Win VS ACE with 70%+ hull | 30 |
| `pixsky.ach.fort` | 要塞陥落 ★ | Fortress Breaker | 要塞攻略をクリア | Clear Fortress Assault | 20 |
| `pixsky.ach.fort4` | 電撃戦 ★ | Blitz | 要塞攻略を4分以内にクリア | Clear Fortress Assault within 4 min | 30 |
| `pixsky.ach.naval` | 海戦の覇者 ★ | Admiral | 大規模海戦で勝利 | Win the Naval Battle | 20 |
| `pixsky.ach.naval5` | 撃沈王 ★ | Ship Hunter | 大規模海戦で自機5隻以上撃沈して勝利 | Win the Naval Battle sinking 5+ ships yourself | 30 |
| `pixsky.ach.nodmg` | 無傷の空域 | Untouchable | ノーマルでWAVE3以降を、ダメージを受けずにクリア | In Normal, clear WAVE 3 or later without taking damage | 20 |
| `pixsky.ach.gacha` | 初ガチャ ★ | First Pull | ガチャを初めて引く | Pull the gacha for the first time | 10 |
| `pixsky.ach.star5` | ★5獲得 ★ | Jackpot | ★5を手に入れる | Get a ★5 | 30 |
| `pixsky.ach.maxup` | フルチューン | Fully Tuned | 全ての強化をMAXに | Max out every upgrade | 30 |
| `pixsky.ach.secret` | 成層圏へ | Edge of Space | 隠しステージを解放 | Unlock the secret stage | 30 |
| `pixsky.ach.mmkill` | ひと休みの一撃 | Coffee Break Kill | メインメニューで敵機を撃墜 | Shoot down an enemy on the main menu | 10 |
| `pixsky.ach.mmace` | 背景の亡霊を討つ | Backdrop Ace | メインメニューでBANSHEEを撃墜 | Shoot down BANSHEE on the main menu | 15 |
| `pixsky.ach.mmgold` | 黄金の翼 | Golden Wing | メインメニューで黄金機《AURUM》を撃墜 | Shoot down the golden 《AURUM》 on the main menu | 15 |
| `pixsky.ach.cat` | 隠れた住人 | Hidden Resident | 空母《HORIZON》の格納庫に住む猫を見つけてタップ | Find and tap the cat living in the hangar of the carrier HORIZON | 10 |
| `pixsky.ach.w15c` | 十五の嵐を越えて | Fifteen Storms | ノーマルのどのマップでもよいので、WAVE15をクリア | Clear WAVE 15 on any Normal map | 20 |
| `pixsky.ach.w30c` | 三十の嵐を越えて | Thirty Storms | ノーマルのどのマップでもよいので、WAVE30をクリア | Clear WAVE 30 on any Normal map | 35 |
| `pixsky.ach.wave20` | 果てなき迎撃 | Endless Intercept | ノーマルでWAVE20に到達 | Reach WAVE 20 in Normal | 25 |
| `pixsky.ach.sd60` | 鉄壁の防空 | Iron Sky | サドンデスで60機撃墜 | Shoot down 60 in Sudden Death | 20 |
| `pixsky.ach.allmaps` | 全空域制覇 | All Skies | 5つのマップすべてでWAVE10をクリア | Clear WAVE 10 on all five maps | 25 |
| `pixsky.ach.mdplat` | 白金の翼章 | Platinum Ace | ノーマル全6マップで白金翼章を獲得 | Earn Platinum Wings on all six Normal maps | 25 |
| `pixsky.ach.upfirst` | 初めての整備 | First Tune-up | 格納庫で機体を強化する | Upgrade your plane in the hangar | 10 |
| `pixsky.ach.rich` | 大富豪 | Tycoon | 所持クレジットが100,000 CRに到達 | Hold 100,000 CR | 20 |
| `pixsky.ach.md10` | 勲章コレクター | Medal Collector | 勲章・トロフィーを10個集める | Collect 10 medals or trophies | 15 |
| `pixsky.ach.navplay` | 出撃！連合艦隊 ★ | Fleet Sortie | 大規模海戦に出撃する | Sortie in the Naval Battle | 15 |
| `pixsky.ach.brush` | 八連戦突破 ★ | Eight in a Row | ボスラッシュをクリア | Clear BOSS RUSH | 35 |
| `pixsky.ach.rg1` | 未知への一歩 ★ | Into the Unknown | SKY ROGUEに出撃する | Sortie in SKY ROGUE | 15 |
| `pixsky.ach.rg10` | 十分間の死闘 ★ | Ten-Minute War | SKY ROGUEで10分生き延びる | Survive 10 minutes in SKY ROGUE | 20 |
| `pixsky.ach.rg20` | 二十分間の地獄 ★ | Twenty in Hell | SKY ROGUEで20分生き延びる | Survive 20 minutes in SKY ROGUE | 25 |
| `pixsky.ach.rg30` | 凱旋 ★ | Triumphant Return | SKY ROGUEで30分間生き延びて凱旋する | Survive all 30 minutes of SKY ROGUE | 45 |
| `pixsky.ach.rgk` | 千機斬り ★ | Thousand Down | SKY ROGUEの1回の出撃で1000機撃墜 | Down 1,000 in one SKY ROGUE run | 25 |
