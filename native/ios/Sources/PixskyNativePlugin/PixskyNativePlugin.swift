import Foundation
import Capacitor
import GameKit
import StoreKit
import UIKit
import Photos

/// PIXEL SKY ネイティブ連携
/// - 振動（UIImpactFeedbackGenerator）
/// - セーブの二重保存（UserDefaults）
/// - Game Center（サインイン・スコア送信・実績・ランキング取得・ダッシュボード表示）
/// - App 内課金（StoreKit 2：製品版=非消耗型 / クレジット=消耗型）
/// - 撮影モードの画像・動画を写真アプリに保存、共有シートで SNS へ共有
/// - みんなの動画掲示板（CloudKit：PixskyCloud.swift）
@objc(PixskyNativePlugin)
public class PixskyNativePlugin: CAPPlugin, CAPBridgedPlugin, GKGameCenterControllerDelegate {
    public let identifier = "PixskyNativePlugin"
    public let jsName = "PixskyNative"
    public let pluginMethods: [CAPPluginMethod] = [
        CAPPluginMethod(name: "haptic", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "kvSet", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "kvGetAll", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "gcAuth", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "gcSubmit", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "gcAchieve", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "gcShow", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "gcLoad", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "iapProducts", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "iapOwned", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "iapBuy", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "iapRestore", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "saveImage", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "saveVideo", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "shareFile", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "boardInfo", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "cloudStatus", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "clipUpload", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "clipList", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "clipVideo", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "clipLike", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "clipReport", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "clipDelete", returnType: CAPPluginReturnPromise)
    ]

    private let kvKey = "pixsky_kv"
    private var updatesTask: Task<Void, Never>?
    private var authCalls: [CAPPluginCall] = []
    private var authStarted = false

    override public func load() {
        // アプリ外（承認待ち・別端末など）で完了した購入を受け取って完了処理する
        updatesTask = Task.detached {
            for await result in Transaction.updates {
                if case .verified(let t) = result {
                    if t.productType == .consumable {
                        // 消耗型（クレジット）はゲーム側に未配布として残し、次回起動時に配る
                        PixskyNativePlugin.addPendingCredit(t.productID)
                    }
                    await t.finish()
                }
            }
        }
    }

    // MARK: - 撮影モード：写真アプリに保存（追加のみの権限）
    @objc func saveImage(_ call: CAPPluginCall) {
        guard let b64 = call.getString("data"), let data = Data(base64Encoded: b64), let img = UIImage(data: data) else {
            call.resolve(["ok": false, "err": "bad image"]); return
        }
        let save = {
            PHPhotoLibrary.shared().performChanges({
                PHAssetChangeRequest.creationRequestForAsset(from: img)
            }) { ok, err in
                call.resolve(["ok": ok, "err": err?.localizedDescription ?? ""])
            }
        }
        if #available(iOS 14, *) {
            PHPhotoLibrary.requestAuthorization(for: .addOnly) { st in
                if st == .authorized || st == .limited { save() } else { call.resolve(["ok": false, "err": "denied"]) }
            }
        } else {
            PHPhotoLibrary.requestAuthorization { st in
                if st == .authorized { save() } else { call.resolve(["ok": false, "err": "denied"]) }
            }
        }
    }

    // MARK: - 撮影モード：動画を写真アプリに保存（mp4。追加のみの権限）
    @objc func saveVideo(_ call: CAPPluginCall) {
        guard let b64 = call.getString("data"), let data = Data(base64Encoded: b64) else {
            call.resolve(["ok": false, "err": "bad data"]); return
        }
        let ext = call.getString("ext") ?? "mp4"
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("pixelsky_\(Int(Date().timeIntervalSince1970)).\(ext)")
        do { try data.write(to: url) } catch { call.resolve(["ok": false, "err": error.localizedDescription]); return }
        let save = {
            PHPhotoLibrary.shared().performChanges({
                PHAssetChangeRequest.creationRequestForAssetFromVideo(atFileURL: url)
            }) { ok, err in
                try? FileManager.default.removeItem(at: url)
                call.resolve(["ok": ok, "err": err?.localizedDescription ?? ""])
            }
        }
        if #available(iOS 14, *) {
            PHPhotoLibrary.requestAuthorization(for: .addOnly) { st in
                if st == .authorized || st == .limited { save() } else { call.resolve(["ok": false, "err": "denied"]) }
            }
        } else {
            PHPhotoLibrary.requestAuthorization { st in
                if st == .authorized { save() } else { call.resolve(["ok": false, "err": "denied"]) }
            }
        }
    }

    // MARK: - 共有シート（X・LINE・Instagram・TikTok など、端末に入っているアプリへ）
    @objc func shareFile(_ call: CAPPluginCall) {
        guard let b64 = call.getString("data"), let data = Data(base64Encoded: b64) else {
            call.resolve(["ok": false, "err": "bad data"]); return
        }
        let name = call.getString("name") ?? "pixelsky.mp4"
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(name)
        do { try data.write(to: url) } catch { call.resolve(["ok": false, "err": error.localizedDescription]); return }
        var items: [Any] = [url]
        if let text = call.getString("text") { items.append(text) }
        DispatchQueue.main.async {
            guard let vc = self.bridge?.viewController else { call.resolve(["ok": false, "err": "no view"]); return }
            let av = UIActivityViewController(activityItems: items, applicationActivities: nil)
            if let pop = av.popoverPresentationController { // iPad はポップオーバーで表示
                pop.sourceView = vc.view
                pop.sourceRect = CGRect(x: vc.view.bounds.midX, y: vc.view.bounds.maxY - 80, width: 1, height: 1)
            }
            av.completionWithItemsHandler = { type, done, _, _ in
                call.resolve(["ok": done, "app": type?.rawValue ?? ""])
            }
            vc.present(av, animated: true)
        }
    }

    // MARK: - 振動
    @objc func haptic(_ call: CAPPluginCall) {
        let style = call.getString("style") ?? "light"
        DispatchQueue.main.async {
            let s: UIImpactFeedbackGenerator.FeedbackStyle = style == "heavy" ? .heavy : (style == "medium" ? .medium : .light)
            let g = UIImpactFeedbackGenerator(style: s)
            g.prepare()
            g.impactOccurred()
            call.resolve()
        }
    }

    // MARK: - セーブの二重保存
    @objc func kvSet(_ call: CAPPluginCall) {
        var cur = (UserDefaults.standard.dictionary(forKey: kvKey) as? [String: String]) ?? [:]
        if let data = call.getObject("data") {
            for (k, v) in data {
                if k == "pixsky_pending_cr" { UserDefaults.standard.removeObject(forKey: k); continue }
                if let s = v as? String { cur[k] = s } else { cur.removeValue(forKey: k) }
            }
        }
        UserDefaults.standard.set(cur, forKey: kvKey)
        call.resolve()
    }

    @objc func kvGetAll(_ call: CAPPluginCall) {
        var d = (UserDefaults.standard.dictionary(forKey: kvKey) as? [String: String]) ?? [:]
        // アプリ外で完了したクレジット購入があれば、ゲーム側に渡す
        let pending = UserDefaults.standard.integer(forKey: "pixsky_pending_cr")
        if pending > 0 { d["pixsky_pending_cr"] = String(pending) }
        call.resolve(["data": d])
    }

    static func addPendingCredit(_ productID: String) {
        let n = UserDefaults.standard.integer(forKey: "pixsky_pending_cr")
        UserDefaults.standard.set(n + 1, forKey: "pixsky_pending_cr")
    }

    // MARK: - Game Center
    @objc func gcAuth(_ call: CAPPluginCall) {
        DispatchQueue.main.async {
            let lp = GKLocalPlayer.local
            if lp.isAuthenticated {
                call.resolve(["authed": true, "name": lp.displayName])
                return
            }
            self.authCalls.append(call)
            if self.authStarted { return }
            self.authStarted = true
            lp.authenticateHandler = { [weak self] vc, _ in
                guard let self = self else { return }
                if let vc = vc {
                    self.bridge?.viewController?.present(vc, animated: true)
                    return
                }
                let ok = GKLocalPlayer.local.isAuthenticated
                let calls = self.authCalls
                self.authCalls = []
                for c in calls { c.resolve(["authed": ok, "name": ok ? GKLocalPlayer.local.displayName : ""]) }
            }
        }
    }

    @objc func gcSubmit(_ call: CAPPluginCall) {
        guard GKLocalPlayer.local.isAuthenticated, let board = call.getString("board") else {
            call.resolve(["ok": false]); return
        }
        let v = call.getInt("value") ?? 0
        GKLeaderboard.submitScore(v, context: 0, player: GKLocalPlayer.local, leaderboardIDs: [board]) { err in
            call.resolve(["ok": err == nil])
        }
    }

    @objc func gcAchieve(_ call: CAPPluginCall) {
        guard GKLocalPlayer.local.isAuthenticated, let id = call.getString("id") else {
            call.resolve(["ok": false]); return
        }
        let a = GKAchievement(identifier: id)
        a.percentComplete = call.getDouble("pct") ?? 100
        a.showsCompletionBanner = false // ゲーム内で独自に表示する
        GKAchievement.report([a]) { err in call.resolve(["ok": err == nil]) }
    }

    @objc func gcShow(_ call: CAPPluginCall) {
        DispatchQueue.main.async {
            let vc = GKGameCenterViewController(state: .leaderboards)
            vc.gameCenterDelegate = self
            self.bridge?.viewController?.present(vc, animated: true)
            call.resolve()
        }
    }

    public func gameCenterViewControllerDidFinish(_ gameCenterViewController: GKGameCenterViewController) {
        gameCenterViewController.dismiss(animated: true)
    }

    @objc func gcLoad(_ call: CAPPluginCall) {
        guard GKLocalPlayer.local.isAuthenticated, let board = call.getString("board") else {
            call.resolve(["err": "not signed in"]); return
        }
        let count = max(1, min(50, call.getInt("count") ?? 10))
        let scope: GKLeaderboard.PlayerScope = (call.getString("scope") == "friends") ? .friendsOnly : .global
        GKLeaderboard.loadLeaderboards(IDs: [board]) { lbs, err in
            guard let lb = lbs?.first else {
                call.resolve(["err": err?.localizedDescription ?? "leaderboard not found"]); return
            }
            lb.loadEntries(for: scope, timeScope: .allTime, range: NSRange(location: 1, length: count)) { local, entries, _, err in
                if let err = err { call.resolve(["err": err.localizedDescription]); return }
                let me = GKLocalPlayer.local.gamePlayerID
                let arr: [[String: Any]] = (entries ?? []).map {
                    ["rank": $0.rank, "name": $0.player.displayName, "value": $0.score, "me": $0.player.gamePlayerID == me]
                }
                var res: [String: Any] = ["entries": arr]
                if let l = local { res["me"] = ["rank": l.rank, "value": l.score] }
                call.resolve(res)
            }
        }
    }

    // MARK: - App 内課金（StoreKit 2）
    @objc func iapProducts(_ call: CAPPluginCall) {
        let ids = call.getArray("ids", String.self) ?? []
        Task {
            do {
                let ps = try await Product.products(for: ids)
                call.resolve(["products": ps.map { ["id": $0.id, "price": $0.displayPrice, "title": $0.displayName] }])
            } catch {
                call.resolve(["err": error.localizedDescription])
            }
        }
    }

    private func ownedIDs() async -> [String] {
        var owned: [String] = []
        for await r in Transaction.currentEntitlements {
            if case .verified(let t) = r, t.revocationDate == nil { owned.append(t.productID) }
        }
        return owned
    }

    @objc func iapOwned(_ call: CAPPluginCall) {
        Task {
            let owned = await self.ownedIDs()
            call.resolve(["owned": owned])
        }
    }

    @objc func iapRestore(_ call: CAPPluginCall) {
        Task {
            try? await AppStore.sync()
            let owned = await self.ownedIDs()
            call.resolve(["owned": owned])
        }
    }

    @objc func iapBuy(_ call: CAPPluginCall) {
        guard let id = call.getString("id") else { call.resolve(["ok": false, "err": "no id"]); return }
        Task {
            do {
                guard let p = try await Product.products(for: [id]).first else {
                    call.resolve(["ok": false, "err": "product not found"]); return
                }
                let result = try await p.purchase()
                switch result {
                case .success(let v):
                    if case .verified(let t) = v {
                        await t.finish()
                        call.resolve(["ok": true, "id": t.productID])
                    } else {
                        call.resolve(["ok": false, "err": "unverified"])
                    }
                case .userCancelled:
                    call.resolve(["ok": false, "cancelled": true])
                case .pending:
                    call.resolve(["ok": false, "pending": true, "err": "pending"])
                @unknown default:
                    call.resolve(["ok": false])
                }
            } catch {
                call.resolve(["ok": false, "err": error.localizedDescription])
            }
        }
    }
}
