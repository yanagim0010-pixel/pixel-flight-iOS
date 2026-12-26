package com.pixsky.nativebridge;

import android.Manifest;
import android.app.Activity;
import android.content.ContentResolver;
import android.content.ContentValues;
import android.content.Context;
import android.content.Intent;
import android.content.SharedPreferences;
import android.net.Uri;
import android.os.Build;
import android.os.Environment;
import android.os.VibrationEffect;
import android.os.Vibrator;
import android.provider.MediaStore;
import android.util.Base64;
import androidx.core.content.FileProvider;
import com.android.billingclient.api.AcknowledgePurchaseParams;
import com.android.billingclient.api.BillingClient;
import com.android.billingclient.api.BillingClientStateListener;
import com.android.billingclient.api.BillingFlowParams;
import com.android.billingclient.api.BillingResult;
import com.android.billingclient.api.ConsumeParams;
import com.android.billingclient.api.PendingPurchasesParams;
import com.android.billingclient.api.ProductDetails;
import com.android.billingclient.api.Purchase;
import com.android.billingclient.api.QueryProductDetailsParams;
import com.android.billingclient.api.QueryPurchasesParams;
import com.getcapacitor.JSArray;
import com.getcapacitor.JSObject;
import com.getcapacitor.PermissionState;
import com.getcapacitor.Plugin;
import com.getcapacitor.PluginCall;
import com.getcapacitor.PluginMethod;
import com.getcapacitor.annotation.CapacitorPlugin;
import com.getcapacitor.annotation.Permission;
import com.getcapacitor.annotation.PermissionCallback;
import java.io.File;
import java.io.FileOutputStream;
import java.io.OutputStream;
import java.util.ArrayList;
import java.util.Collections;
import java.util.HashMap;
import java.util.HashSet;
import java.util.Iterator;
import java.util.List;
import java.util.Map;
import java.util.Set;

/**
 * PIXEL SKY ネイティブ連携（Android）。関数の名前と戻り値は iOS 版（PixskyNativePlugin.swift）とそろえる。
 * - 振動 / セーブの二重保存（SharedPreferences）/ 撮影モードの保存と共有 / アプリ内課金（Google Play Billing 8）
 * - ランキングと実績は端末内の自己ベストのみ（Google Play ゲームは未対応。gc* は「サインインしていない」を返す）
 */
@CapacitorPlugin(
    name = "PixskyNative",
    permissions = { @Permission(alias = "store", strings = { Manifest.permission.WRITE_EXTERNAL_STORAGE }) }
)
public class PixskyNativePlugin extends Plugin {

    private static final String PREF = "pixsky_kv";
    private static final String PENDING = "pixsky_pending_cr";
    /** 使い切りの商品（クレジット）。それ以外は買い切りとして扱う */
    private static final Set<String> CONSUMABLE = new HashSet<>(Collections.singletonList("pixsky.cr10"));

    private BillingClient billing;
    private final Map<String, ProductDetails> details = new HashMap<>();
    private PluginCall buying;

    private interface Then { void run(boolean ok); }

    @Override
    public void load() {
        billing = BillingClient.newBuilder(getContext())
            .setListener((r, list) -> onPurchases(r, list))
            .enablePendingPurchases(PendingPurchasesParams.newBuilder().enableOneTimeProducts().build())
            .enableAutoServiceReconnection()
            .build();
        // アプリの外で完了した購入を受け取る
        connect(ok -> { if (ok) sweep(null); });
    }

    // ---------- 振動 ----------
    @PluginMethod
    public void haptic(PluginCall call) {
        String s = call.getString("style", "light");
        long ms = "heavy".equals(s) ? 38 : "medium".equals(s) ? 20 : 10;
        int amp = "heavy".equals(s) ? 220 : "medium".equals(s) ? 140 : 80;
        Vibrator v = (Vibrator) getContext().getSystemService(Context.VIBRATOR_SERVICE);
        if (v != null && v.hasVibrator()) {
            if (Build.VERSION.SDK_INT >= 26) v.vibrate(VibrationEffect.createOneShot(ms, amp));
            else v.vibrate(ms);
        }
        call.resolve();
    }

    // ---------- セーブの二重保存 ----------
    private SharedPreferences kv() { return getContext().getSharedPreferences(PREF, Context.MODE_PRIVATE); }

    @PluginMethod
    public void kvSet(PluginCall call) {
        JSObject d = call.getObject("data", new JSObject());
        SharedPreferences.Editor e = kv().edit();
        for (Iterator<String> it = d.keys(); it.hasNext(); ) {
            String k = it.next();
            Object v = d.opt(k);
            if (v instanceof String) e.putString(k, (String) v); else e.remove(k);
        }
        e.apply();
        call.resolve();
    }

    @PluginMethod
    public void kvGetAll(PluginCall call) {
        JSObject d = new JSObject();
        for (Map.Entry<String, ?> e : kv().getAll().entrySet()) d.put(e.getKey(), String.valueOf(e.getValue()));
        JSObject r = new JSObject();
        r.put("data", d);
        call.resolve(r);
    }

    private void addPending(int n) {
        int c = 0;
        try { c = Integer.parseInt(kv().getString(PENDING, "0")); } catch (NumberFormatException ignored) {}
        kv().edit().putString(PENDING, String.valueOf(c + n)).apply();
    }

    // ---------- ランキング・実績（未対応） ----------
    @PluginMethod public void gcAuth(PluginCall call) { JSObject r = new JSObject(); r.put("authed", false); r.put("name", ""); call.resolve(r); }
    @PluginMethod public void gcSubmit(PluginCall call) { ok(call, false, null); }
    @PluginMethod public void gcAchieve(PluginCall call) { ok(call, false, null); }
    @PluginMethod public void gcShow(PluginCall call) { ok(call, false, null); }
    @PluginMethod public void gcLoad(PluginCall call) { JSObject r = new JSObject(); r.put("err", "not signed in"); call.resolve(r); }

    private void ok(PluginCall call, boolean ok, String err) {
        JSObject r = new JSObject();
        r.put("ok", ok);
        if (err != null) r.put("err", err);
        call.resolve(r);
    }

    // ---------- 撮影モード：端末に保存 ----------
    @PluginMethod public void saveImage(PluginCall call) { save(call); }
    @PluginMethod public void saveVideo(PluginCall call) { save(call); }

    private void save(PluginCall call) {
        if (Build.VERSION.SDK_INT < 29 && getPermissionState("store") != PermissionState.GRANTED) {
            requestPermissionForAlias("store", call, "storeDone");
            return;
        }
        final boolean video = "saveVideo".equals(call.getMethodName());
        getBridge().execute(() -> {
            try {
                byte[] b = Base64.decode(call.getString("data", ""), Base64.DEFAULT);
                if (b.length == 0) { ok(call, false, "bad data"); return; }
                String ext = video ? call.getString("ext", "mp4") : (b[0] == (byte) 0x89 ? "png" : "jpg");
                String name = "pixelsky_" + System.currentTimeMillis() + "." + ext;
                String mime = video ? "video/" + ext : ("png".equals(ext) ? "image/png" : "image/jpeg");
                String dir = (video ? Environment.DIRECTORY_MOVIES : Environment.DIRECTORY_PICTURES);
                ContentResolver cr = getContext().getContentResolver();
                ContentValues v = new ContentValues();
                v.put(MediaStore.MediaColumns.DISPLAY_NAME, name);
                v.put(MediaStore.MediaColumns.MIME_TYPE, mime);
                Uri base = video ? MediaStore.Video.Media.EXTERNAL_CONTENT_URI : MediaStore.Images.Media.EXTERNAL_CONTENT_URI;
                if (Build.VERSION.SDK_INT >= 29) {
                    v.put(MediaStore.MediaColumns.RELATIVE_PATH, dir + "/PIXEL SKY");
                    v.put(MediaStore.MediaColumns.IS_PENDING, 1);
                } else {
                    File d = new File(Environment.getExternalStoragePublicDirectory(dir), "PIXEL SKY");
                    if (!d.exists() && !d.mkdirs()) { ok(call, false, "no folder"); return; }
                    v.put(MediaStore.MediaColumns.DATA, new File(d, name).getAbsolutePath());
                }
                Uri u = cr.insert(base, v);
                if (u == null) { ok(call, false, "no uri"); return; }
                try (OutputStream o = cr.openOutputStream(u)) { o.write(b); }
                if (Build.VERSION.SDK_INT >= 29) {
                    v.clear();
                    v.put(MediaStore.MediaColumns.IS_PENDING, 0);
                    cr.update(u, v, null, null);
                }
                ok(call, true, "");
            } catch (Exception e) { ok(call, false, String.valueOf(e.getMessage())); }
        });
    }

    @PermissionCallback
    private void storeDone(PluginCall call) {
        if (getPermissionState("store") == PermissionState.GRANTED) save(call); else ok(call, false, "denied");
    }

    // ---------- 共有 ----------
    @PluginMethod
    public void shareFile(PluginCall call) {
        try {
            byte[] b = Base64.decode(call.getString("data", ""), Base64.DEFAULT);
            String name = new File(call.getString("name", "pixelsky.mp4")).getName();
            File f = new File(getContext().getCacheDir(), name);
            try (FileOutputStream o = new FileOutputStream(f)) { o.write(b); }
            Uri u = FileProvider.getUriForFile(getContext(), getContext().getPackageName() + ".fileprovider", f);
            String ext = name.substring(name.lastIndexOf('.') + 1).toLowerCase();
            Intent i = new Intent(Intent.ACTION_SEND);
            i.setType(ext.equals("png") ? "image/png" : ext.startsWith("jp") ? "image/jpeg" : "video/" + ext);
            i.putExtra(Intent.EXTRA_STREAM, u);
            if (call.getString("text") != null) i.putExtra(Intent.EXTRA_TEXT, call.getString("text"));
            i.addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION);
            Intent c = Intent.createChooser(i, null);
            c.addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION);
            getActivity().startActivity(c);
            ok(call, true, null);
        } catch (Exception e) { ok(call, false, String.valueOf(e.getMessage())); }
    }

    // ---------- 課金（Google Play Billing） ----------
    private void connect(Then t) {
        if (billing.isReady()) { t.run(true); return; }
        final boolean[] once = { false };
        billing.startConnection(new BillingClientStateListener() {
            @Override public void onBillingSetupFinished(BillingResult r) {
                if (once[0]) return;
                once[0] = true;
                t.run(r.getResponseCode() == BillingClient.BillingResponseCode.OK);
            }
            @Override public void onBillingServiceDisconnected() {}
        });
    }

    private void query(List<String> ids, Runnable done) {
        List<QueryProductDetailsParams.Product> ps = new ArrayList<>();
        for (String id : ids) ps.add(QueryProductDetailsParams.Product.newBuilder().setProductId(id).setProductType(BillingClient.ProductType.INAPP).build());
        if (ps.isEmpty()) { done.run(); return; }
        billing.queryProductDetailsAsync(QueryProductDetailsParams.newBuilder().setProductList(ps).build(), (r, res) -> {
            for (ProductDetails d : res.getProductDetailsList()) details.put(d.getProductId(), d);
            done.run();
        });
    }

    @PluginMethod
    public void iapProducts(PluginCall call) {
        List<String> ids = new ArrayList<>();
        try { ids = call.getArray("ids", new JSArray()).toList(); } catch (Exception ignored) {}
        final List<String> want = ids;
        connect(ok -> {
            if (!ok) { JSObject r = new JSObject(); r.put("err", "store unavailable"); call.resolve(r); return; }
            query(want, () -> {
                JSArray a = new JSArray();
                for (String id : want) {
                    ProductDetails d = details.get(id);
                    if (d == null || d.getOneTimePurchaseOfferDetails() == null) continue;
                    JSObject o = new JSObject();
                    o.put("id", id);
                    o.put("price", d.getOneTimePurchaseOfferDetails().getFormattedPrice());
                    o.put("title", d.getName());
                    a.put(o);
                }
                JSObject r = new JSObject();
                r.put("products", a);
                call.resolve(r);
            });
        });
    }

    /** 所有している商品を調べ、未処理の購入を片づける。買い切りの一覧を call に返す */
    private void sweep(PluginCall call) {
        billing.queryPurchasesAsync(QueryPurchasesParams.newBuilder().setProductType(BillingClient.ProductType.INAPP).build(), (r, list) -> {
            JSArray owned = new JSArray();
            for (Purchase p : list) {
                if (p.getPurchaseState() != Purchase.PurchaseState.PURCHASED) continue;
                boolean cons = isConsumable(p);
                if (!cons) for (String id : p.getProducts()) owned.put(id);
                if (cons) consume(p, ok -> { if (ok) addPending(p.getQuantity()); });
                else acknowledge(p);
            }
            if (call != null) { JSObject o = new JSObject(); o.put("owned", owned); call.resolve(o); }
        });
    }

    private boolean isConsumable(Purchase p) { for (String id : p.getProducts()) if (CONSUMABLE.contains(id)) return true; return false; }

    private void acknowledge(Purchase p) {
        if (p.isAcknowledged()) return;
        billing.acknowledgePurchase(AcknowledgePurchaseParams.newBuilder().setPurchaseToken(p.getPurchaseToken()).build(), r -> {});
    }

    private void consume(Purchase p, Then t) {
        billing.consumeAsync(ConsumeParams.newBuilder().setPurchaseToken(p.getPurchaseToken()).build(), (r, tok) -> t.run(r.getResponseCode() == BillingClient.BillingResponseCode.OK));
    }

    private void owned(PluginCall call) {
        connect(ok -> { if (ok) sweep(call); else { JSObject r = new JSObject(); r.put("err", "store unavailable"); call.resolve(r); } });
    }

    @PluginMethod public void iapOwned(PluginCall call) { owned(call); }
    @PluginMethod public void iapRestore(PluginCall call) { owned(call); }

    @PluginMethod
    public void iapBuy(PluginCall call) {
        String id = call.getString("id");
        if (id == null) { ok(call, false, "no id"); return; }
        if (buying != null) { ok(call, false, "busy"); return; }
        connect(ok -> {
            if (!ok) { ok(call, false, "store unavailable"); return; }
            query(Collections.singletonList(id), () -> {
                ProductDetails d = details.get(id);
                Activity act = getActivity();
                if (d == null || act == null) { ok(call, false, "product not found"); return; }
                BillingFlowParams.ProductDetailsParams.Builder b = BillingFlowParams.ProductDetailsParams.newBuilder().setProductDetails(d);
                if (d.getOneTimePurchaseOfferDetails() != null && d.getOneTimePurchaseOfferDetails().getOfferToken() != null) b.setOfferToken(d.getOneTimePurchaseOfferDetails().getOfferToken());
                BillingFlowParams fp = BillingFlowParams.newBuilder().setProductDetailsParamsList(Collections.singletonList(b.build())).build();
                act.runOnUiThread(() -> {
                    buying = call;
                    BillingResult r = billing.launchBillingFlow(act, fp);
                    if (r.getResponseCode() != BillingClient.BillingResponseCode.OK) finishBuy(r, null);
                });
            });
        });
    }

    private void finishBuy(BillingResult r, String id) {
        PluginCall c = buying;
        buying = null;
        if (c == null) return;
        JSObject o = new JSObject();
        int code = r.getResponseCode();
        o.put("ok", id != null);
        if (id != null) o.put("id", id);
        else if (code == BillingClient.BillingResponseCode.USER_CANCELED) o.put("cancelled", true);
        else o.put("err", code == BillingClient.BillingResponseCode.OK ? "pending" : "code " + code);
        c.resolve(o);
    }

    private void onPurchases(BillingResult r, List<Purchase> list) {
        // すでに持っている買い切りを買おうとしたときは、購入できたものとして返す
        if (r.getResponseCode() == BillingClient.BillingResponseCode.ITEM_ALREADY_OWNED && buying != null) { finishBuy(r, buying.getString("id")); return; }
        if (r.getResponseCode() != BillingClient.BillingResponseCode.OK || list == null) { finishBuy(r, null); return; }
        for (Purchase p : list) {
            String id = p.getProducts().isEmpty() ? null : p.getProducts().get(0);
            if (p.getPurchaseState() != Purchase.PurchaseState.PURCHASED) { finishBuy(r, null); continue; } // 保留中（後払いなど）
            if (isConsumable(p)) {
                boolean mine = buying != null;
                consume(p, ok -> { if (mine) finishBuy(r, ok ? id : null); else if (ok) addPending(p.getQuantity()); });
            } else { acknowledge(p); finishBuy(r, id); }
        }
    }
}
