# Igigal 3.3.0

*Igigal* Sümercede "bilge, büyük göz" demek: hem görür (hedef bulucu, zar takibi) hem bilir (kâr hesabı).

WoW Forever (Interface 16001) için dört araç tek eklentide:

1. **Balıkçılık kâr takibi:** saatlik kazanç, AH değeri, sandıklar, oturum geçmişi.
2. **Need / Greed zar takibi:** kim Need, kim Greed attı, zarlar, kazanan, zindan geçmişi.
3. **Meslek kâr analizi:** 12 mesleğin tarifleri, maliyet / satış / net kâr, ters malzeme araması, üret-mi-al-mı, üretim planı ve alışveriş listesi.
4. **Hedef bulucu:** ilk harflerle mob / NPC / oyuncu bulma, daire işareti, yön oku, sesli uyarı. Ölü olanı seçmez.

Diller: Türkçe, English, Deutsch, Français, Русский, 中文 (Ayarlar > Dil).

## Kurulum
Bu 5 klasörün hepsini `World of Warcraft\_<sürüm>_\Interface\AddOns\` içine kopyala:

| Klasör | İçerik | Zorunlu mu |
|---|---|---|
| `Igigal` | Çekirdek: ana pencere, ayarlar, diller, fiyatlar, minimap | Evet |
| `Igigal_Fishing` | Balıkçılık + Balık Geçmişi | İsteğe bağlı |
| `Igigal_Rolls` | Need / Greed zar takibi | İsteğe bağlı |
| `Igigal_Crafting` | Meslek kâr analizi | İsteğe bağlı |
| `Igigal_Finder` | Hedef bulucu | İsteğe bağlı |
| `Igigal_Inventory` | Envanter: her karakterin çanta, banka, posta ve hesap bankası; meslek penceresinde "Malzemeler nerede?" paneli, eşya ipucunda "kimde kaç tane" | İsteğe bağlı |

Eski "Balık & Ganimet" ayar ve geçmişin ilk açılışta kendiliğinden taşınır.
Modüller (EllesmereUI gibi) oyunun AddOn listesinden veya Ayarlar > Modüller bölümünden
açılıp kapatılır. Kapalı modül hiç yüklenmez; bellek ve işlemci harcamaz.
Eski `FishingProfitTracker` ve `CraftProfitAnalyzer` klasörlerini kaldır (aynı komutları kullanır).
Oyunu **tamamen kapatıp aç** (yazı tipi dosyaları `/reload` ile yüklenmez). Oyunda `/fal` yaz.

## Güvenlik (ban riski)
- Eklenti oyunun herkese açık olaylarını okur. Otomatik olta atmaz, tıklamaz, loot toplamaz,
  zar atmaz, üretim yapmaz, AH'de alım/satım yapmaz. Bu fonksiyonlar kodda hiç yok.
- Hedef alma yalnızca **senin tıklamanla / tuşunla** olur: Blizzard'ın güvenli makro butonu
  (`/cleartarget`, `/targetexact isim`, `/cleartarget [dead]`). RareScanner'ın kullandığı yöntemin aynısı.
- `/tar` yazdığında hedefi oyun alır; eklenti sadece ardından bakar (ok ve ses ekler).
- İşaret (daire vb.) sadece Hedef bulucu butonuna tıklayınca / tuşuna basınca, güvenli makrodaki `/tm` komutuyla konur. Eklenti kodu `SetRaidTarget` çağırmaz (bu istemcide korumalı). Birden çok canlı eşleşme varsa her birine farklı işaret konur.
- Sohbete yalnızca sen butona basınca yazar. Blizzard pencerelerine dokunmaz. Gizli kanal yok.

## 3.3.0
- Yeni modül **Igigal_Inventory**: malzemelerin çanta, banka, posta, hesap bankası ve alt karakterlerdeki yeri; meslek penceresinin yanında panel, eşya ipucunda satırlar, Meslekler > Plan'da eksik hesabı her yerden. Sadece okur.

## 3.2.2 değişiklikleri
- Varsayılan dil İngilizce (Ayarlar > Dil'den değiştirilir). Simge: göz (Spell_Holy_MindVision).
- Hedef: "Ara" butonu tek tıkla arar, hedef alır ve işaretler (InsecureActionButtonTemplate; savaş dışında).
- Hedef: ekranın üstünde dönen yön oku + mesafe, hedef ekrandan çıksa da son bilinen yere göre çalışır; mini haritada noktalı yol.
- Hedef: X / sağ tık ile kapatma; izleme listesinde satır başına X ve "Temizle".
- Meslekler: Balıkçılık listeden çıkarıldı.
- Balıkçılık: oltadan çıkan sandık/kutular (ör. Mithril Bound Trunk) SANDIK olarak sayılır.

## Blizzard kurallarına uyum

Kaynaklar: Blizzard UI Add-On Development Policy (8 kural), Midnight "Combat Philosophy and Addon Disarmament" duyurusu, Blizzard Developer API Terms of Use.

| Kural | Igigal'de | Durum |
|---|---|---|
| 1. Ücretsiz olmalı | Ücretsiz; premium/ücretli özellik yok. | Uyuyor |
| 2. Kod tamamen görünür olmalı | Bütün Lua kodu açık metin; gizleme/şifreleme yok. | Uyuyor |
| 3. Sunucuya ve oyunculara zarar vermemeli (aşırı sohbet, gereksiz disk okuma, düşük FPS) | Sohbete sadece senin tıklamanla yazar. Fiyatlar tek seferlik dizinden, taramalar parça parça; ağır işler 0,5 sn aralıkla. | Uyuyor |
| 4. Reklam yok | Yok. | Uyuyor |
| 5. Oyun içinde bağış isteme yok | Yok (eski sürümdeki bağış butonu yeni sürümde hiç yok). | Uyuyor |
| 6. Uygunsuz içerik yok (T for Teen) | Yok. | Uyuyor |
| 7. Kullanım Şartları ve EULA'ya uymalı (otomasyon/bot yok) | Olta, loot, zar, üretim, AH, hedef alma otomatik değil. Hedef alma sadece tıklama/tuşla, Blizzard'ın güvenli butonuyla. | Uyuyor |
| 8. Blizzard özellikleri kapatabilir | Her oyun çağrısı korumalı (pcall); kapatılan özellik eklentiyi çökertmez. | Uyuyor |
| Midnight: savaşta rekabet avantajı yok | Hedef bulucu savaşta durur (tarama, uyarı, ok, otomatik işaret yok). Diğer özellikler savaş bilgisi kullanmaz. | Düzeltildi |
| Midnight: gizli (secret) değerlere bakılmaz | Oyunun gizlediği her değer okunmadan atlanır. | Uyuyor |
| Midnight ruhu: PvP avantajı yok | Düşman oyuncular aranmaz/uyarılmaz/işaretlenmez; savaş alanı ve arenada bulucu kapalı. | Düzeltildi |
| Geliştirici API Şartları (web API'leri) | Igigal Battle.net web API'lerini kullanmaz; bu şartlar ona uygulanmaz. Yine de adında Blizzard markası yok, veri satmaz/paylaşmaz. | Kapsam dışı |

## Meslekler: veri nereden geliyor?
WoW Forever'da 12 meslek ve 2000'den fazla tarif var; hayran sitelerinin sayıları birbirini
tutmuyor (Demircilik için 462 / 506 / 512). En doğru kaynak oyunun kendisi: bir meslek penceresi
açıldığında eklenti tarifleri (malzeme, adet, ürün, üretim miktarı) oyundan okur ve hesap genelinde
saklar. Bütün karakterlerin meslekleri aynı katalogda toplanır.

Fiyatlar: Auctioneer (son taramadaki en düşük buyout), Auctionator, TSM, AuctionMaster.
- "Son tarama" veya "7 günlük ortalama" (AH her kapandığında kaydedilen yerel örnekler; en az 2 örnek, 15 dk arayla).
- Satıcıdan alınabilen malzemeler (iplik, flux, şişe): bir satıcı penceresi açınca fiyatı öğrenilir, AH'den ucuzsa kullanılır.
- Net kâr = satış × 0,95 − malzeme maliyeti. Fiyatı eksik tarif kârlı gösterilmez, listenin sonuna gider.

## Komutlar
| Komut | İşlev |
|---|---|
| `/igi` (`/igigal`, `/fal`) | Ana pencere |
| `/fal balik`, `/fal zar`, `/fal meslek`, `/fal hedef`, `/fal ayar` | İlgili sekme |
| `/bul isim` | İlk harflerle hedef ara (boş: durdur) |
| `/tar isim` | Oyunun kendi komutu; eklenti ok ve ses ekler (işaret için butona tıkla) |
| `/cpa`, `/cpa tara`, `/cpa yenile`, `/cpa ornekle` | Meslek sekmesi / tarama / yenile / fiyat örnekle |
| `/fal takip`, `/fal test` | Zar takip penceresi / test zarı |
| `/fal bitir`, `/fal sifirla`, `/fal rapor` | Balık oturumu |
| `/fal hata` | Son hatalar |

Tuş atamaları: Oyun Menüsü > Tuş Atamaları > Eklentiler > Igigal
(Ana pencere, Zar takip penceresi, Hedef bulucu: hedef al).

## Oyunda test edilmesi gerekenler
Kod Forever istemcisinde çalıştırılmadı (bilgisayarda oyun yok). Sözdizimi bir Lua 5.1 denetleyicisiyle kontrol edildi.
1. Meslek penceresi açınca "N tarif okundu" mesajı geliyor mu?
2. `/tar` + isim yazınca ok ve ses geliyor mu? Butona tıklayınca daire işareti konuyor ve yeni aramada yeni hedefe geçiyor mu? "blocked" uyarısı çıkmıyor mu?
3. Hedef butonuna tıklayınca hedef alınıyor mu, ölüyse bırakılıyor mu?
4. Dil değiştirip "Uygula" deyince arayüz o dilde mi?
Sorun olursa `/fal hata` çıktısını gönder.
