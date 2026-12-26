import Foundation
import Capacitor
import CloudKit

/// みんなの動画掲示板（CloudKit 公開データベース）
///
/// レコード型（詳しくは CLOUDKIT_SETUP.md）
/// - Clip      : 動画本体。video(Asset) / ext / title / codename / duration / author
///               → 作成者だけが書き換え・削除できる（既定の権限）
/// - ClipStat  : 一覧用。recordName = "stat_<ClipのrecordName>"
///               title / codename / duration / thumb(Asset) / likes / reports / hidden / created / author / clip
///               → いいね数・通報数を誰でも増やせるよう「Authenticated に Write」を付与する
/// - Like      : recordName = "like_<clip>_<user>"（1人1回）
/// - Report    : recordName = "rep_<clip>_<user>"（1人1回）reason
///
/// 通報が REPORT_LIMIT 人に達したら hidden = 1 にして一覧から外す。
extension PixskyNativePlugin {
    static let REPORT_LIMIT: Int64 = 6

    private var ckContainer: CKContainer {
        if let id = Bundle.main.object(forInfoDictionaryKey: "PixskyCloudContainer") as? String, !id.isEmpty {
            return CKContainer(identifier: id)
        }
        return CKContainer.default()
    }
    private var ckDB: CKDatabase { ckContainer.publicCloudDatabase }

    private static var ckUser: String?
    private static var ckCursors: [String: CKQueryOperation.Cursor] = [:]

    private func ckErr(_ e: Error) -> String {
        if let ce = e as? CKError {
            switch ce.code {
            case .notAuthenticated: return "noicloud"
            case .networkUnavailable, .networkFailure: return "offline"
            case .quotaExceeded: return "quota"
            case .permissionFailure: return "permission"
            case .unknownItem: return "notfound"
            case .serverRecordChanged: return "conflict"
            case .requestRateLimited, .zoneBusy, .serviceUnavailable: return "busy"
            default: return "ck\(ce.code.rawValue)"
            }
        }
        return e.localizedDescription
    }

    /// iCloud にサインインしているユーザーの recordName（Like/Report の重複防止に使う）
    private func ckMe() async throws -> String {
        if let u = PixskyNativePlugin.ckUser { return u }
        let st = try await ckContainer.accountStatus()
        guard st == .available else { throw CKError(.notAuthenticated) }
        let id = try await ckContainer.userRecordID()
        PixskyNativePlugin.ckUser = id.recordName
        return id.recordName
    }

    /// 数値フィールドを競合リトライ付きで増減する（ClipStat の likes / reports）
    private func ckBump(_ statName: String, field: String, by d: Int64, hideAt: Int64? = nil) async throws -> CKRecord {
        let rid = CKRecord.ID(recordName: statName)
        for _ in 0..<6 {
            let r = try await ckDB.record(for: rid)
            let v = max(0, ((r[field] as? Int64) ?? 0) + d)
            r[field] = v as CKRecordValue
            if let lim = hideAt, v >= lim { r["hidden"] = 1 as CKRecordValue }
            do {
                let res = try await ckDB.modifyRecords(saving: [r], deleting: [], savePolicy: .ifServerRecordUnchanged, atomically: false)
                if case .success(let saved)? = res.saveResults[rid] { return saved }
                if case .failure(let e)? = res.saveResults[rid] { throw e }
                return r
            } catch let e as CKError where e.code == .serverRecordChanged {
                try await Task.sleep(nanoseconds: 150_000_000)
                continue
            }
        }
        throw CKError(.serverRecordChanged)
    }

    private func tmpFile(_ data: Data, _ ext: String) throws -> URL {
        let u = FileManager.default.temporaryDirectory.appendingPathComponent("ck_\(UUID().uuidString).\(ext)")
        try data.write(to: u)
        return u
    }

    // MARK: - 掲示板を入れた組み立てか { on }（ios-setup.sh の PIXSKY_BOARD=0 で外せる。外したときに CloudKit を呼ぶとアプリが落ちるため、先に確かめる）
    @objc func boardInfo(_ call: CAPPluginCall) {
        let id = Bundle.main.object(forInfoDictionaryKey: "PixskyCloudContainer") as? String ?? ""
        call.resolve(["on": !id.isEmpty])
    }

    // MARK: - 状態確認 { ok, status: available|noAccount|restricted|..., user }
    @objc func cloudStatus(_ call: CAPPluginCall) {
        Task {
            do {
                let st = try await ckContainer.accountStatus()
                let name: String = {
                    switch st {
                    case .available: return "available"
                    case .noAccount: return "noAccount"
                    case .restricted: return "restricted"
                    case .temporarilyUnavailable: return "temporarilyUnavailable"
                    default: return "unknown"
                    }
                }()
                var out: [String: Any] = ["ok": st == .available, "status": name]
                if st == .available, let u = try? await ckMe() { out["user"] = u }
                call.resolve(out)
            } catch { call.resolve(["ok": false, "err": ckErr(error)]) }
        }
    }

    // MARK: - 投稿 { data(base64 動画), ext, thumb(base64 jpeg), title, codename, duration } → { ok, id }
    @objc func clipUpload(_ call: CAPPluginCall) {
        guard let b64 = call.getString("data"), let vd = Data(base64Encoded: b64) else { call.resolve(["ok": false, "err": "bad data"]); return }
        let ext = call.getString("ext") ?? "mp4"
        let title = String((call.getString("title") ?? "").prefix(24))
        let cn = String((call.getString("codename") ?? "").prefix(12))
        let dur = call.getDouble("duration") ?? 0
        let th = call.getString("thumb").flatMap { Data(base64Encoded: $0) }
        Task {
            var tmp: [URL] = []
            defer { tmp.forEach { try? FileManager.default.removeItem(at: $0) } }
            do {
                let me = try await ckMe()
                let vu = try tmpFile(vd, ext); tmp.append(vu)
                let clip = CKRecord(recordType: "Clip")
                clip["video"] = CKAsset(fileURL: vu)
                clip["ext"] = ext as CKRecordValue
                clip["title"] = title as CKRecordValue
                clip["codename"] = cn as CKRecordValue
                clip["duration"] = dur as CKRecordValue
                clip["author"] = me as CKRecordValue
                let stat = CKRecord(recordType: "ClipStat", recordID: CKRecord.ID(recordName: "stat_" + clip.recordID.recordName))
                stat["clip"] = clip.recordID.recordName as CKRecordValue
                stat["title"] = title as CKRecordValue
                stat["codename"] = cn as CKRecordValue
                stat["duration"] = dur as CKRecordValue
                stat["likes"] = 0 as CKRecordValue
                stat["reports"] = 0 as CKRecordValue
                stat["hidden"] = 0 as CKRecordValue
                stat["created"] = Date() as CKRecordValue
                stat["author"] = me as CKRecordValue
                if let th = th { let tu = try tmpFile(th, "jpg"); tmp.append(tu); stat["thumb"] = CKAsset(fileURL: tu) }
                let res = try await ckDB.modifyRecords(saving: [clip, stat], deleting: [], savePolicy: .allKeys, atomically: false)
                for (_, r) in res.saveResults { if case .failure(let e) = r { throw e } }
                call.resolve(["ok": true, "id": clip.recordID.recordName])
            } catch { call.resolve(["ok": false, "err": ckErr(error)]) }
        }
    }

    // MARK: - 一覧 { sort: new|top|mine, more: bool } → { ok, items:[{id,title,codename,duration,likes,thumb,mine,liked,author}], more }
    @objc func clipList(_ call: CAPPluginCall) {
        let sort = call.getString("sort") ?? "new"
        let more = call.getBool("more") ?? false
        Task {
            do {
                let me = (try? await ckMe()) ?? ""
                let page: (matchResults: [(CKRecord.ID, Result<CKRecord, Error>)], queryCursor: CKQueryOperation.Cursor?)
                if more, let cur = PixskyNativePlugin.ckCursors[sort] {
                    page = try await ckDB.records(continuingMatchFrom: cur, resultsLimit: 24)
                } else {
                    let pred: NSPredicate = sort == "mine" ? NSPredicate(format: "author == %@", me) : NSPredicate(format: "hidden == 0")
                    let q = CKQuery(recordType: "ClipStat", predicate: pred)
                    q.sortDescriptors = sort == "top" ? [NSSortDescriptor(key: "likes", ascending: false), NSSortDescriptor(key: "created", ascending: false)] : [NSSortDescriptor(key: "created", ascending: false)]
                    page = try await ckDB.records(matching: q, resultsLimit: 24)
                }
                PixskyNativePlugin.ckCursors[sort] = page.queryCursor
                var recs: [CKRecord] = []
                for (_, r) in page.matchResults { if case .success(let rec) = r { recs.append(rec) } }
                // 自分がいいね済みか（like_<clip>_<me> が存在するか）をまとめて確認
                var liked = Set<String>()
                if !me.isEmpty && !recs.isEmpty {
                    let ids = recs.compactMap { $0["clip"] as? String }.map { CKRecord.ID(recordName: "like_\($0)_\(me)") }
                    if let found = try? await ckDB.records(for: ids, desiredKeys: []) {
                        for (id, r) in found { if case .success = r { liked.insert(id.recordName) } }
                    }
                }
                let items: [[String: Any]] = recs.map { r in
                    let cid = (r["clip"] as? String) ?? ""
                    var thumb = ""
                    if let a = r["thumb"] as? CKAsset, let u = a.fileURL, let d = try? Data(contentsOf: u) { thumb = d.base64EncodedString() }
                    let au = (r["author"] as? String) ?? ""
                    return ["id": cid, "title": r["title"] as? String ?? "", "codename": r["codename"] as? String ?? "",
                            "duration": r["duration"] as? Double ?? 0, "likes": r["likes"] as? Int64 ?? 0,
                            "hidden": (r["hidden"] as? Int64 ?? 0) > 0,
                            "created": ((r["created"] as? Date) ?? Date()).timeIntervalSince1970 * 1000,
                            "thumb": thumb, "author": au, "mine": au == me, "liked": liked.contains("like_\(cid)_\(me)")]
                }
                call.resolve(["ok": true, "items": items, "more": page.queryCursor != nil])
            } catch { call.resolve(["ok": false, "err": ckErr(error)]) }
        }
    }

    // MARK: - 動画の取得 { id } → { ok, path }（JS 側で Capacitor.convertFileSrc して <video> に渡す）
    @objc func clipVideo(_ call: CAPPluginCall) {
        guard let id = call.getString("id") else { call.resolve(["ok": false, "err": "no id"]); return }
        Task {
            do {
                let r = try await ckDB.record(for: CKRecord.ID(recordName: id))
                guard let a = r["video"] as? CKAsset, let src = a.fileURL else { call.resolve(["ok": false, "err": "noasset"]); return }
                let ext = (r["ext"] as? String) ?? "mp4"
                let dst = FileManager.default.temporaryDirectory.appendingPathComponent("clip_\(id).\(ext)")
                try? FileManager.default.removeItem(at: dst)
                try FileManager.default.copyItem(at: src, to: dst)
                call.resolve(["ok": true, "path": dst.absoluteString, "ext": ext])
            } catch { call.resolve(["ok": false, "err": ckErr(error)]) }
        }
    }

    // MARK: - いいね { id, on } → { ok, likes, liked }
    @objc func clipLike(_ call: CAPPluginCall) {
        guard let id = call.getString("id") else { call.resolve(["ok": false, "err": "no id"]); return }
        let on = call.getBool("on") ?? true
        Task {
            do {
                let me = try await ckMe()
                let lid = CKRecord.ID(recordName: "like_\(id)_\(me)")
                if on {
                    let rec = CKRecord(recordType: "Like", recordID: lid)
                    rec["clip"] = id as CKRecordValue
                    do { _ = try await ckDB.save(rec) }
                    catch let e as CKError where e.code == .serverRecordChanged { // 既にいいね済み
                        call.resolve(["ok": true, "liked": true, "dup": true]); return
                    }
                    let s = try await ckBump("stat_\(id)", field: "likes", by: 1)
                    call.resolve(["ok": true, "liked": true, "likes": s["likes"] as? Int64 ?? 0])
                } else {
                    do { _ = try await ckDB.deleteRecord(withID: lid) }
                    catch let e as CKError where e.code == .unknownItem { call.resolve(["ok": true, "liked": false, "dup": true]); return }
                    let s = try await ckBump("stat_\(id)", field: "likes", by: -1)
                    call.resolve(["ok": true, "liked": false, "likes": s["likes"] as? Int64 ?? 0])
                }
            } catch { call.resolve(["ok": false, "err": ckErr(error)]) }
        }
    }

    // MARK: - 通報 { id, reason } → { ok, reports, hidden, dup }（同じ人の通報は1回だけ数える）
    @objc func clipReport(_ call: CAPPluginCall) {
        guard let id = call.getString("id") else { call.resolve(["ok": false, "err": "no id"]); return }
        let reason = String((call.getString("reason") ?? "").prefix(40))
        Task {
            do {
                let me = try await ckMe()
                let rec = CKRecord(recordType: "Report", recordID: CKRecord.ID(recordName: "rep_\(id)_\(me)"))
                rec["clip"] = id as CKRecordValue
                rec["reason"] = reason as CKRecordValue
                do { _ = try await ckDB.save(rec) }
                catch let e as CKError where e.code == .serverRecordChanged {
                    call.resolve(["ok": true, "dup": true]); return
                }
                let s = try await ckBump("stat_\(id)", field: "reports", by: 1, hideAt: PixskyNativePlugin.REPORT_LIMIT)
                call.resolve(["ok": true, "reports": s["reports"] as? Int64 ?? 0, "hidden": (s["hidden"] as? Int64 ?? 0) > 0])
            } catch { call.resolve(["ok": false, "err": ckErr(error)]) }
        }
    }

    // MARK: - 自分の投稿を削除 { id } → { ok }
    @objc func clipDelete(_ call: CAPPluginCall) {
        guard let id = call.getString("id") else { call.resolve(["ok": false, "err": "no id"]); return }
        Task {
            do {
                let me = try await ckMe()
                let stat = try await ckDB.record(for: CKRecord.ID(recordName: "stat_\(id)"))
                guard (stat["author"] as? String) == me else { call.resolve(["ok": false, "err": "permission"]); return }
                _ = try await ckDB.modifyRecords(saving: [], deleting: [CKRecord.ID(recordName: id), stat.recordID])
                call.resolve(["ok": true])
            } catch { call.resolve(["ok": false, "err": ckErr(error)]) }
        }
    }
}
