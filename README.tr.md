<p align="center"><img src="media/NavigatorForever_logo-400.png" width="220" alt="Navigator Forever"></p>

# Navigator Forever

Sürüm 0.7.0 · WoW Forever (1.60.1) & Classic Era (1.15.9) · [English README](README.md)

0.2.3'e kadar adı **Map Forever** idi. CurseForge'da bu adı başka bir eklenti kullandığı için 0.3.0'dan itibaren klasör `NavigatorForever`, komut `/nf`.

**Navigator Forever**, Dünya Haritası, Minimap, Görev takibi, Harita Keşfi ve 150/225+ Meslek ilerlemesini WoW Forever'ın kendi Camelot bronz tasarımında birleştiren kapsamlı bir harita eklentisidir. Tek `.toc` dosyasıyla hem **WoW Forever (1.60.1)** hem de **Classic Era (1.15.9)** üzerinde çalışır; Forever'ın halihazırda sunduğu özellikleri çiftlememek için istemciye göre akıllı varsayılanlar uygular.

**Dağdan değil, yoldan götürür:** 3D oku, Dünya Haritası ve Minimap sizi iki kıtanın ve Zephras Isle'ın gerçek yolları, vadileri, köprüleri ve tünelleri boyunca, kendi yol ağıyla götürür.

<p align="center"><img src="media/gallery/16_roads.jpg" width="860" alt="Yol tepelerin çevresinden dolaşıyor"></p>

<p align="center"><img src="media/shot_navigation.png" alt="Zincir Başına Git ile 3D pusula ve Blizzard harita pini"></p>

---

## Özellikler

### 1. Doğal 4 Sekmeli Sağ Panel (`Görevler` / `Keşif` / `Meslek` / `Ayarlar`)
- Doğrudan Blizzard'ın kendi QuestLog sanat varlıklarıyla (`QuestLog-main-background`, `questlog-frame`, `SearchBoxTemplate`, `MinimalScrollBar`, `questlog-icon-ticksquare`, `questlog-icon-setting`) oluşturulmuştur ve oyunun / FlareUI'nin canlı yazı tipini otomatik kullanır.
- **Harita (`M`) ile Otomatik Açılır:** WoW Forever'da varsayılan olarak haritanın sağındaki Görev Günlüğü yuvasına sıfır taşma ile oturur (`openPanelWithMap = true`, Ayarlar'dan değiştirilebilir).
- **`[<?]` / `[>?]` ve Tam Ekran Kilitli Davranış:** Blizzard'ın sağ panelini gizlediğinde veya haritayı tam ekran yaptığında Navigator Forever da beraber gizlenir; tekrar açıldığında kaymadan tam yerine oturur.
- **Navigator Forever butonu** (haritanın sol kenarındaki yuvarlak pusula butonu): Navigator Forever paneli ile Blizzard'ın orijinal Görev Günlüğü arasında geçiş yapar.
- **Birebir Blizzard Üst Çubuğu:** Geniş arama kutusu, tıklanabilir **`Görev: 40/40`** toplam Görev Günlüğü sayacı (tıklayınca veya `Esc` ile Blizzard Görev Günlüğüne döner) ve sağ köşede Ayarlar dişlisi.

<p align="center"><img src="media/shot_blizzard_questlog.png" alt="Navigator Forever butonu Blizzard'ın orijinal Görev Günlüğüne geçer"></p>

### 2. Görevler Sekmesi: Görev Günlüğün ve Bölgede Kalanlar
- **Oyunun kendi Görev Günlüğü gibi görünür:** açılıp kapanan aynı başlıklar, her görevin seviyesi ve adı, altında da yalnızca kalan işi (`- 0/4 Thick Leather`). Adın arkasında oyunun kendi etiketi durur: `(Elit)`, `(Zindan)`, `(Baskın)` ya da `(PvP)`; elit görevin seviyesinde `+` da olur (`[46+]`). Hedefleri biten görev nereye götürüleceğini söyler.
- **Sırayı harita belirler:** günlüğünün, baktığın haritada işi olan başlıkları üstte ve açık durur. Günlüğün geri kalanı bir çizginin altında kapalıdır, bir tıkla açılır.
- **`Alınabilir Görevler (21)` ve `Henüz Alınamayanlar (16)`** elindeki görevlerin ardından gelir: bölgede alabileceklerin ve sonradan açılacaklar; bunların altında önce hangi görevin geldiği yazar. Girişi bölgede olan zindanların görevleri de, zindanın adıyla buradadır. Yalnızca karakterinin yapabileceği görevler listelenir. Başlık bir tıkla açılıp kapanır, bu ikisi bıraktığın gibi kalır. Elinde o bölgenin görevi yoksa `Alınabilir Görevler` baştan açıktır.
- **Alınabilecek görevler için [Questie](https://www.curseforge.com/wow/addons/questie) gerekir** (oyun içinde canlı okunur; Questie'nin kodu veya verisi eklentiye dahil değildir). Questie yoksa sekme Görev Günlüğünü listeler. Navigator Forever'ın geri kalanı Questie olmadan da çalışır.
- **Zindan ya da baskının içindeyken** harita boş `Azeroth` yerine o zindanın görevleriyle açılır: önce elindekiler, sonra `Alınabilir: Maraudon (1)`.
- **`Zindan` bağlantısı (`Dungeon Book Forever`):** `Zindan` sekmesine tıklayınca (veya `/nf zindan <ad>` yazınca) bağımsız kardeş eklentimiz **Dungeon Book Forever** yüklüyse doğrudan açılır — 37 zindan ve baskının görsel kart galerisini, boss/trash ganimetlerini, görev zincirlerini ve ekrana sabitlenen kompakt takipçisini Navigator Forever'ın 3D navigasyon oku, yol rotası, görev odağı ve panel içi görev detayıyla (`NavigatorForeverAPI`) birleştirir. Yüklü değilse sekmede eklentiyi tanıtan kısa bir bilgi kartı görünür.
- **Zanaat, meslek, sınıf, zindan ve baskın görevleri** her haritada Görev Günlüğündeki kendi başlıklarının altındadır. Zindan başlığının üstüne gelince seviyesi ve girişi yazar; bir başlığa sağ tık, bölgesinin haritasını açar.
- **Kıta haritalarında** günlüğünün tamamı kapalı başlıklarla, altında da `Kalimdor Bölgeleri` listelenir: her bölgede görevlerin kaçını bitirdiğin (`12/45`) ve elinde görev olan bölgelerde bir `?`; teslime hazır görev varsa altın rengi. Üstüne gelince o görevler görünür, tıklayınca bölgenin haritası açılır.
- **Başka bölgelerin aktif görevleri:** Görev Günlüğü'nde başka bir bölgenin altında duran görev, hedefi ya da teslimi hangi haritadaysa orada da, kendi başlığının altında listelenir (The Hinterlands'e bakarken Feralas'tan `Testing the Vessel`). Kıta haritalarında aktif görev sayılır, o haritada işi kalmayınca üstten iner; bölgenin kendi görev sayacı değişmez.
- **Görev süreleri:** Süreli bir görevin satırında kalan süre geri sayar (`Kalan Süre: 34:30`), tooltip'inde `Kalan süre: 34 dk 30 sn` yazar. Çalışan görev süreleri harita kapalıyken de WoW Forever'ın kendi çerçevesindeki küçük `Görev Süreleri` penceresinde görünür: her süreli görevin adı ve altında oyunun nefes çubuğu gibi çizilen, süre bittikçe boşalan bir çubuk, onun altında `Kalan Süre: 34:30`. Çubuk mavi; görev tamamlanınca yeşil, son dakikada kırmızı. Pencere sürüklenerek taşınır; sağ üstteki düğme onu kalan süreyle yalnızca başlık satırına küçültür, tekrar basınca geri açar. Ayarlar'daki `Görev Sürelerini Ekranda Göster` kapatır, `Sıfırla` okun altına geri koyar. Pencere minimap'in kendi menülerinin altında kalır. `/nf sure` ile hepsini süreli görev olmadan deneyebilirsin: Görev Günlüğündeki ilk iki göreve 1:30 ve 45:00'lık sahte süreler verir.
- **Bölgede ne kadar ilerledin:** `Alınabilir Görevler` başlığının üstüne gelince orada biten görevlerin sayısı yazar (`1/39`). Haritanın altındaki çubuk ve `Keşif` sekmesi geri kalanı gösterir: seviye, balıkçılık ve keşif (`3/20 (%15)`).
- **Arama:** görevin, başlığın ya da önce gelen görevin adına veya seviyeye göre; başlıklar bulunanlarla açılır.
- **Düşük seviye görevleri gizle** (Ayarlar'da) alınabilecek gri görevleri WoW'un kendi eşiğiyle (`GetQuestGreenRange()`) listeden çıkarır, Görev Günlüğündeki görevleri asla. Kaç görev çıkardığını başlığın tooltip'i söyler.
- **Panel İçi Görev Detayı** (alınmamış görevler için): seviye ve en düşük seviye, ön görev durumu, kısa görev özeti, ödüller (XP, para, itibar), görev veren ve teslim NPC'si koordinatıyla ve görev zinciri (`Ön:` / `Sonraki:` satırları `Tamam`, `Aktif` veya `Eksik` olarak işaretli; tıklayınca o görev açılır, `< Back` ile geri dönülür).
- **Tek tıkla navigasyon:** `Navigasyon Başlat`, `Zincir Başına Git` (zincirin ilk görevi eksikse) ve `Teslime Git` ekranın üstündeki 3D navigasyon okunu doğrudan NPC'ye çevirir.
- **Çift yönlü Görev Odaklama, Questie Tracker menüsü ve Camelot Görev İşlem Menüsü:**
  - Elindeki bir görevin önündeki yuvarlak işarete tıklayarak (veya `Shift+Sol Tık` ile) **Questie Tracker** ve WoW Super Tracking ile çift yönlü odak açıp kapatabilirsin. Questie Tracker'dan bir göreve odaklandığında veya seçtiğinde panel otomatik `Görevler` sekmesine geçer, engelleyen aramayı temizler, görevin başlığını açar, görevi vurgular ve doğrudan o satıra kaydırır. Odaktaki görevin başlığı her haritada açıktır.
  - **Questie Tracker** üzerinde bir göreve sağ tıklayınca menüye `Navigator Forever: 3D Ok`, `Navigator Forever: Panelde Göster` ve `Objectives >` altında her hedef için `Navigator Forever: 3D Ok` eklenir.
  - Görevler sekmesindeki herhangi bir görev satırına **Sağ Tık** yapınca (`Ctrl` veya fazladan satır düğmesi olmadan) **Camelot Görev İşlem Menüsü** açılır: `3D Ok Koy` (ve hedef bazlı 3D Ok kısayolları), Odakla/Odaktan Çık, Bölgeye Git, Görev Detayını Aç, Oyunun Görev Günlüğünü Göster, Görevi Paylaş ve Görevi Bırak (Blizzard'ın onay penceresiyle).
- **Dünya ve Kıta Haritasında donmasız performans:** Hafif önbellekli bölge görev sayaçları, kare başına süre bütçeli kademeli kıta listesi yüklemesi, Görev Günlüğü öncelikli kategori taraması ve akıllı `QUEST_LOG_UPDATE` önbellek koruması sayesinde Dünya Haritasını açmak ve kıtalar arası geçmek anında ve akıcı çalışır.
- **Akıllı Tıklama:**
  - **Göreve sol tık** → Navigator Forever'ın panel içi Görev Detayı açılır (görev veren ve teslim NPC'sinin 3D portresiyle). Sizde olan görevde ilerlemeniz, Görev Günlüğü'ndeki metni ve eşya ödülleri de görünür; `Navigasyon Başlat` görevin istediği yere ya da teslim yerine götürür. Classic Era'da sizde olan görev oyunun kendi Görev Günlüğü'nde açılır.
  - **Herhangi bir görev satırına sağ tık** → Camelot Görev İşlem Menüsünü açar (`3D Ok Koy`, hedef bazlı 3D ok, Odak, Bölgeye Git, Detay, Oyunun Görev Günlüğü, Paylaş, Bırak).
  - **Yuvarlak işaret / `Shift+Sol Tık` (aktif görev)** → Questie Tracker ile çift yönlü görev odağını açar/kapatır.
  - **Sohbete yazarken `Shift+Sol Tık` (herhangi bir görev)** → görevi sohbete bağlar, oyunun kendi Görev Günlüğündeki gibi.
- **Blizzard Görev Detay Sayfasında `3D Navigasyon` Butonu:** `< Back` butonunun yanında yer alır (Classic Era'da `QuestLogFrame` üzerinde); açık olan görevin canlı hedefine veya teslim NPC'sine tek tıkla 3D ok ve pin koyar.

<p align="center"><img src="media/shot_quests.png" alt="Görevler sekmesinde haritadaki görevleriniz ve Bölge Bilgi Çubuğu"></p>

<p align="center"><img src="media/gallery/04_detail.jpg" width="860" alt="Bir görevin ayrıntıları ve Azshara haritasında görevi verene giden yol"></p>

<p align="center"><img src="media/shot_quest_detail.png" width="49%" alt="Panel içi görev detayı: özet, ödüller ve zincir"> <img src="media/shot_chains.png" width="49%" alt="Sonradan açılan görevler ve gerektirdikleri"></p>

<p align="center"><img src="media/shot_quest_timers.png" alt="Görev Süreleri penceresi: her süreli görev için WoW Forever'ın kendi zamanlayıcı çubuğu ve altında kalan süre"></p>

### 3. Haritada Sağ Tık & Shift+Tık ile Navigasyon (Taint-Free)
- Haritada oyunun görev teslimi (`?`), aktif hedef (`...`), mavi görev alanı (`QuestBlob`), **Questie harita ikonu** (Sağ tık) ya da zindan/uçuş noktalarına **Sağ Tık** (veya **Shift+Tık**) yapınca **bölgeden çıkmadan** 3D Navigasyon Oku o noktaya döner. Boş haritada sağ tık yine normal şekilde bölgeden çıkar.
- **Blizzard Map Pin koymaz:** Navigator Forever haritaya oyunun sarı/mavi harita iğnesini bırakmaz; yalnızca kendi 3D Navigasyon Okunu (veya seçildiyse TomTom'u) çalıştırır.
- **Questie'nin harita ikonlarında** Sağ Tık 3D oku o noktaya çevirir; Shift+Tık Questie'ye aittir (görevi gizler). Sohbet satırı açıkken Shift+Tık her zamanki gibi görevi sohbete bağlar.
- **Dungeon Journal:** WoW Forever'da Dungeon Journal eklentisi yüklüyse zindan girişine Shift+Tık o zindanın Dungeon Journal sayfasını açar (Sağ tık ve raid girişlerinde yine 3D ok konur). Ne Forever'da ne Classic Era'da oyunun kendi zindan haritaları var; bu yüzden Navigator Forever kendisi zindan haritası açamaz.

### 4. Harita Açma (Keşif) Noktaları & Doğal Harita Sisi
- Resmi DB2 verileriyle doğrulanmış **45 WoW Forever bölgesi** (**Zephras Isle**, **Riverglades**, **Shen'dralas**, **Mount Hyjal** dahil) ve **41 Classic Era bölgesi**.
- **4 Seçilebilir Özel Keşif İkonu** (Ayarlar sekmesinden veya `/nf ikon` ile `/reload` gerekmeden anında değiştirilebilir): **Pusula** (mavi-altın Logo Madalyonu, varsayılan — `DiscoveryPin.tga`), **Dürbün** (antika bronz — `DiscoverySpyglass.tga`), **Mavi** yıldız ve **Altın** yıldız (`DiscoveryStar.tga`); harita ve Questie'nin üstünde, oyuncu oku ve parti noktalarının altında doğru katmanda görünür.
- **Orijinal Harita Sisi Korunur:** Varsayılan olarak Blizzard'ın keşif sisi bozulmaz (`revealFog = false`). Bir keşif noktasının üzerine gelindiğinde (ve aktif hedefte kalıcı olarak) kapalı araziyi açmadan yalnızca bölgenin gerçek sınırını gösteren **düz saydam mavi/yeşil silüet** çizilir. İstenirse Ayarlar'dan 5 renk tonuyla (*Mavi*, *Sepya*, *Koyu*, *Altın*, *Doğal*) tam sis kaldırma açılabilir.
- **Otomatik Keşif Turu:** Bir alt bölge açıldığı anda seni kalan en yakın keşif noktasına otomatik yönlendirir.
- **Bölge Bilgi Çubuğundan Hızlı Aç/Gizle:** Haritanın altındaki çubukta keşif simgesine ve sayacına (`16/26 (62%)`) **tek sol tıkla** keşif pinlerini anında açıp gizleyebilirsin (gizliyken simge ve yüzde soluklaşır; sağ tık gerektirmez).

<p align="center"><img src="media/shot_discovery_toggle.png" alt="Bölge Bilgi Çubuğundan sol tıkla keşif noktalarını göster ve gizle"></p>

### 5. Meslek Sekmesi: 150 ve 225 Sonrası Nerede Öğrenilir?
- **9 mesleğin tamamı için doğrulanmış 35 NPC** (Simya, Demircilik, Büyüleme, Mühendislik, Dericilik, Terzilik, Aşçılık, Balıkçılık, İlk Yardım), Alliance, Horde ve tarafsız, koordinatlarıyla:
  - **Uzman (125–225):** kitap satıcıları ve uzman eğitmenler (ör. Büyüleme için *Kitta Firewind* ve *Hgarth*)
  - **Artisan (225–300):** artisan eğitmenleri ve artisan görevleri
  - **Uzmanlıklar:** Armorsmith, Weaponsmith, Gnomish ve Goblin Mühendislik, Dragonscale, Elemental ve Tribal Dericilik görev verenleri ve eğitmenleri
- **Senin mesleklerin veya hepsi:** `Bende Olanlar` (varsayılan, `onlyMyProfessions = true`) yalnızca karakterindeki meslekleri anlık seviyenle (`Aşçılık 225/225`) listeler; `150 Kitap`, `225+ Görev` ve `Tümü` her mesleği gösterir, böylece henüz öğrenmediğin bir mesleği de planlayabilirsin. `Bende Olanlar` / `Tümü` arasında geçiş Dünya Haritası ve Minimap pinlerini anında günceller.
- **Otomatik Öğrenilmiş Meslek Algılama:** WoW Forever'da `GetProfessions` / `C_SkillInfo`, Classic Era'da `GetSkillLineInfo`.
- **`/nf meslek`** sekmeyi açar; NPC, meslek veya bölgeye göre arama yapılır, satıra tıklayınca o harita açılır ve 3D pusula NPC'ye döner.

<p align="center"><img src="media/shot_profs_all.png" width="49%" alt="Meslek sekmesi, Tümü: tüm mesleklerin eğitmen, görev ve kitap satıcıları"> <img src="media/shot_profs_mine.png" width="49%" alt="Meslek sekmesi, kendi mesleklerin"></p>

### 6. Minimap Pin Desteği
- Dünya Haritası'nda açık olan tüm Navigator Forever pinleri (**Meslek kitap satıcıları, 225+ görev/uzmanlık verenler ve eğitmenler**, **Keşif Noktaları**, açıksa **Zindanlar**, Classic Era'da **Uçuş Noktaları**) artık **Minimap'te de** birebir görünür.
- Canlı zoom yarıçapı (`C_Minimap.GetViewRadius()` + Classic Era zoom tablosu), **Kare (FlareUI)** ve **Yuvarlak** minimap şekli, dönen minimap, tooltip ve tıklayınca 3D ok desteği sunar.
- **Sağ tıkla, oraya git (`minimapRightClickNav = true`):** Minimap'in herhangi bir noktasına sağ tıklayınca 3D ok orayı, Questie'nin Minimap ikonunda o görevi gösterir (ikonda ikinci sağ tık kaldırır). Sol tık yine ping atar.
- **Dünya Haritası'ndakiyle aynı tıklamalar:** Sol tık 3D oku kurar, etkin pinde kaldırır; keşif pininde `Shift+Sol Tık` en yakın keşfedilmemiş noktaya yönlendirir. Pinler, başka eklentilerin Minimap üzerine koyduğu tıklama katmanlarının (FlareUI'nin kare minimap'i) üstünde, minimap düğme çekmecelerinin ve menülerinin altında durur.

### 7. Tam 3D Navigasyon Oku (9 Stil), Varışta Otomatik Temizleme & Ceset Takibi
- **8 Gerçek 3D Perspektifli Ok Stili + Klasik Pusula Halkası** (Ayarlar'dan veya `/nf stil` ile `/reload` gerekmeden anında değiştirilebilir): **Sancak 3D** *(varsayılan)*, **Altın 3D**, **Mızrak 3D**, **Kanat 3D**, **Kristal 3D**, **Obsidyen**, **Buzul 3D**, **Ejder 3D** (her biri 88 açılı gerçek 3D eğimli sprite-sheet ve yön açısına göre Zümrüt → Altın → Yakut renk değiştiren gömülü çekirdekle), ayrıca el boyaması bronz **Pusula** halkası (`CompassRing.tga` + `Arrow.tga` + `ArrowGem.tga`). Metre/kilometre mesafe ve canlı hıza göre ETA gösterir.
- **Hedefe Gelince Otomatik Kaldırma (`autoClearOnArrival = true`):** Hedefe ~18 yard yaklaşınca 3D ok otomatik temizlenir (dibinde durduğun NPC'ye tıkladığında anında kaybolmama korumasıyla).
- **Savaşta Otomatik Gizleme (`hideHudInCombat = true`):** Savaşta 3D oku gizler, savaş bitince hedefi kaybetmeden geri getirir; WoW Forever 12.x gizli (secret) değerlerine karşı korumalıdır.
- **Oyunun Düzenleme Modu'nda taşınır ve boyutlanır** (`Esc` > `Edit Mode`): okun ve Görev Süreleri penceresinin orada ayrı birer kutusu var; her düzen için ayrı yer, mıknatıs (ızgara, ekranın ortası ve kenarları, öteki çerçeveler), `%50`–`%150` arası boyut ve `Ne zaman görünsün` (ok: her zaman ya da savaş dışında; süreler: ayrıca zindan ve baskın dışında). Süre penceresinde hizalama da var: küçültülünce yerinde kalan kenar. Gösterecek bir şey yokken kutuda örnek durur. Okta Alt + sürükle ve pencereyi sürükleme yine çalışır.
- **Otomatik Ceset Takibi (`trackCorpse = true`):** Ölünce kızıl pusula okuyla cesedini gösterir (kıta içi bölgeler arası dahil), canlanınca eski hedefine geri döner.
- **Uzak hedefe yol tarifi (`travelAdvice = true`):** uzaktaki ya da öbür kıtadaki hedef için pusula en çabuk yolun ilk adımını gösterir (tarafının bir kuşçusu, zeplin kulesi ya da gemi iskelesi, Hearthstone ya da Mage teleportu) ve adını yazar (`Kuşçu: Orgrimmar > Gadgetzan`); kalan adımlar altında sıralanır (`Kuşçu > Gemi > Kuşçu`). Yol sohbete bir kez yazılır, Dünya Haritası'nda nokta dizisi olarak, duraklarında oyunun kendi resimleriyle çizilir: kuşçu, oyunun jeneriğindeki goblin zeplini, tarafının gemisi (Alliance kalyonu ya da Horde dretnotu) ve Hearthstone. Uçuş yalnızca bu karakterin açtığı kuşçular arasında önerilir: onları bir kuşçuyla konuştuğunda (her kıtada bir kez) ve yeni bir uçuş yolu keşfettiğinde öğrenir. Hedefin yakınındaki kuşçu daha kapalıysa yol `Bölgeye git: Felwood` adımıyla biter ve ok seni oraya götürür.
- **Yaya yol, yolları izler:** yürüyeceğiniz ya da binekle gideceğiniz kısım dağların üstünden düz çizgiyle değil; gerçek yollar, vadiler, köprüler ve tüneller boyunca çizilir. Ok yolun biraz ilerisini gösterir, mesafe ve süre de yol boyuncadır. Minimap de aynı altın noktaları çevrenizde gösterir; siz yürürken yerde sabit dururlar. Yol ağı bizimdir, oyunun kendi arazisinden çıkarıldı: biri WoW Forever (Zephras Isle dahil), biri Classic Era için. Hedefe yaklaşınca ve cesedinize giderken ok düz gösterir.
- **Başkentlerde sokak sokak:** Orgrimmar, Thunder Bluff, Undercity, Stormwind City, Ironforge ve Darnassus'un içinde yol, hedefe kadar sokakları, köprüleri, rampaları ve tünelleri izler; dışarıdan gelirken kapıdan girer.
- **Uçuş süreleri (`showFlightTimes = true`):** uçuş haritasında gidebileceğin bir yerin ücretinin altında tahmini süre ve aktarma sayısı yazar (`Tahmini uçuş: ~6 dk 37 sn (1 aktarma)`). Oraya ilk uçuşundan sonra o uçuşun süresi görünür. Tahminler bizimdir, oyunun dosyalarındaki uçuş yollarının uzunluğundan hesaplandı.
- **Gizli geçitler ve tüneller (`showHiddenPasses = false`):** 58 geçit ve tünelin (Classic Era'da 48) bölge haritasında, kıta haritasında ve Minimap'te, nereyi nereye bağladığını söyleyen bir pini var; neredeyse hiçbirini Dünya Haritası çizmez: Undercity'nin kanalizasyonu, Darkwhisper Gorge'un tünelleri, Twilight Grove'un patikası. Yolun gizli bir geçitten geçiyorsa adı sohbette yazar. Pinler kapalı gelir: haritanın altındaki çubukta duran mağara simgesi hepsini tek tıkla gösterir ve gizler.
- **Bölge girişleri (`showZoneEntrances = true`):** bölge haritasında yeşil bir ok, yandaki bölgeye giden her yolu, kapıyı, köprüyü ve asansörü gösterir (54 geçiş, Classic Era'da 47); nereye gittiğini ve oranın seviyelerini yazar.
- **Zindanın kendi haritası (`showDungeonMap = true`):** 25 eski zindan ve baskının içinde Dünya Haritası, Blizzard'ın o yer için yaptığı çizimle ve bulunduğunuz katta açılır (68 kat; Scholomance yalnızca WoW Forever'da). Oklar ya da fare tekerleği öteki katlara geçirir, `Dünya Haritası` düğmesi ya da sağ tık dünyayı gösterir. FlareUI, Leatrix Maps ya da Forever Dungeon Journal kendi zindan haritasını gösteriyorsa o kalır.
- **Üzerinde bosslar (`showBossPins = true`):** 224 bossun yerinde bir işaret durur, FlareUI'nin zindan haritasında da; birkaç yerden birinde çıkan bossun her olası yerinde daha soluk bir işaret vardır ("Burada olabilir"). **Dungeon Book Forever** yüklüyse işaret bossun kendi yüzü olur, üzerine gelince seviyesi de yazar; bu turda ölen boss grileşir ve üstüne kırmızı X gelir. İşarete tıklayınca bossun düşürdükleri yanında bir pencerede açılır (eski bir Dungeon Book Forever zindanın sayfasını açar).
- **Üzerinde bulunduğunuz oda (`showDungeonRoom = true`):** bulunduğunuz odanın çevresinde altın bir halka durur, FlareUI'nin zindan haritasında da; adı olmayan geçitlerde son oda soluk olarak kalır. Oyun zindan içinde tam yer vermez, yalnızca odanın adını söyler: 18 zindan ve baskında, İngilizce adlarıyla 157 oda (Dire Maul yalnızca Classic Era'da).
- **TomTom:** TomTom yüklüyse Navigator Forever bir kez sorar: yolu kendi 3D pusulası mı göstersin, TomTom'un oku mu? TomTom seçilince her hedef (görevler, keşif noktaları, meslekler, zindanlar, uçuşlar, harita Shift+Tık, `/nf way`, ceset) tek bir TomTom hedefi olur ve pusula gizli kalır. Ayarlar'dan (`Pusula Yerine TomTom Okunu Kullan`) ya da `/nf ok` ile değiştirilir.

<p align="center"><img src="media/gallery/18_minimap.jpg" width="860" alt="Aynı yol Dünya Haritası'nda ve Minimap'te"></p>

<p align="center"><img src="media/gallery/20_flights.jpg" width="860" alt="Uçuş haritasında ücretin altında tahmini uçuş süresi"></p>

<p align="center"><img src="media/gallery/21_entrances.jpg" width="860" alt="Orgrimmar: ana kapıda yeşil ok"></p>

<p align="center"><img src="media/gallery/22_passes.gif" width="860" alt="Bilgi çubuğundaki küçük mağaraya tıklayınca Kalimdor'un geçitleri ve tünelleri görünüyor"></p>

<p align="center"><img src="media/gallery/17_targets.gif" width="860" alt="Haritada bir yere tıklanıyor: noktalar ve 3D ok yol boyunca oraya götürüyor"></p>

<p align="center"><img src="media/shot_corpse_3d.png" alt="Oyun içi gerçek 3D navigasyon oku ile ceset takibi, mesafe ve ETA"> <img src="media/arrows_3d_showcase.png" width="440" alt="8 farklı gerçek 3D perspektifli navigasyon oku stili"></p>

### 8. Bölge Bilgi Çubuğu
- Haritanın altında, ortada (büyük harita ekranı kaplıyorsa alt kenarın içinde) antika bronz plaka (`InfoBar.tga`) üzerinde **Görev Seviyesi**, canlı balıkçılık becerine göre renkli **Balıkçılık Seviyesi**, **Görev Sayısı** ve **Keşif %** bilgisini gösterir; kıta haritasında fareyle bölgelerin üzerine gelince o bölgenin özetini anlık yansıtır.
- Yeri sabittir; Ayarlar'dan **`%70–%140`** arası büyütüp küçültebilir, `/nf sifirla` ile varsayılana döndürebilirsin.
- **9 yeni WoW Forever 1.60.1 zindanı** (Blizzard'ın kendi çizdiği zindan girişleriyle çiftlenmez); Classic Era'da ayrıca uçuş noktaları ve koordinat çubuğu.
- **Haritanın penceresi (`moveMap = true`):** Dünya Haritasını başlığından tutup ekranda istediğin yere sürükle; bir dahaki sefere de orada açılır. Yürürken harita ayarladığın kadar saydamlaşır (`%10–%95`), fare üzerindeyken saydam olmaz. Büyük harita kendi yerinde kalır; haritayı başka bir eklenti taşıyorsa ona da karışılmaz.

### 9. Ayarlar Sekmesi: Her Özelliği Aç veya Kapat
Yukarıdaki her şey **Ayarlar** sekmesinden (dişli butonu veya `/nf ayar`) açılıp kapatılabilir; sekmenin kendi arama kutusu vardır:
- **Keşif ve Harita Sisi:** keşif pinleri, 4 keşif ikonu (*Pusula*, *Dürbün*, *Mavi*, *Altın*), keşfedilmiş noktaları da göster, üzerine gelince alanı vurgula, Otomatik Keşif Turu, keşfedilmemiş sisi kaldır, keşfedilmemiş alanları renklendir (*Mavi*, *Sepya*, *Koyu*, *Altın*, *Doğal*).
- **Harita ve Pusula:** paneli haritayla birlikte aç, düşük seviye görevleri gizle, Bölge Bilgi Çubuğu, meslek NPC'leri, yalnızca öğrendiğim meslekler, karşı fraksiyonun meslek NPC'leri, Minimap pinleri, Minimap düğmesi, zindan ve raid girişleri, 3D Navigasyon oku + 9 seçilebilir ok stili (8 tam 3D + Pusula), pusula yerine TomTom okunu kullan (TomTom yüklüyse), savaşta gizle, varışta otomatik temizle, yol tarifi (yollar, kuşçu, Hearthstone, zeplin), uçuş haritasında uçuş süresi, haritada Sağ Tık & Shift+Tık navigasyonu, Minimap'te sağ tık navigasyonu, gizli geçitler, bölge girişleri, zindanın haritası, bossları ve bulunduğunuz oda, ceset takibi.
- **Görünüm ve Araçlar:** harita ölçeği ve Bilgi Çubuğu boyutu (`%70–%140`) ile sıfırlama, haritayı başlığından taşıma, hareket ederken saydamlaşması ve o andaki opaklığı, dil (`TR / EN`), gerçek Türkçe harfler veya ASCII ve sohbete durum raporu.

<p align="center"><img src="media/shot_settings.png" width="74%" alt="Ayarlar sekmesi"> <img src="media/shot_settings_2.png" width="22%" alt="Ayarlar sekmesi, pusula ve görünüm seçenekleri"></p>

---

## Hızlı Kullanım & Kısayollar

| Konum | Eylem | Sonuç |
|---|---|---|
| **Dünya Haritası (`M`)** | Haritayı aç | WoW Forever'da Navigator Forever paneli sağda otomatik açılır |
| **Üst `Görev: 40/40` kutusu** | Sol tık (veya `Esc`) | Blizzard'ın kendi Görev Günlüğüne geçiş yapar |
| **Blizzard `[<?]` / `[>?]`** | Tıkla | Görev Günlüğü ve Navigator Forever panelini birlikte gizler/açar |
| **Navigator Forever harita butonu** | Sol tık / Shift+Tık | Navigator Forever ile Blizzard'ın orijinal Görev Günlüğü arasında geçiş / En yakın keşif noktasına yönlendir |
| **Görevler sekmesinde başlık** | Sol tık / Sağ tık | Aç veya kapat / Bölgesinin haritasını aç |
| **Aktif görev satırı** | Sol tık / Sağ tık / Yuvarlak işaret (`Shift+Tık`) | Panel içi Görev Detayı (Classic Era: oyunun Görev Günlüğü) / Camelot Görev Menüsü / Görev Odağını aç-kapat |
| **Herhangi bir görev satırı, sohbete yazarken** | Shift+Sol Tık | Görevi sohbete bağla |
| **Alınabilir / Ön görev satırı** | Sol tık / Sağ tık | Panel içi Görev Detayı (3D NPC portreleriyle) / Camelot Görev Menüsü |
| **Questie Tracker görevi** | Sağ tık | `Navigator Forever: 3D Ok`, `Panelde Göster` ve `Objectives >` altında hedef bazlı `3D Ok` |
| **Haritada görev / Questie ikonu / mavi alan / POI** | Sağ tık (veya Shift+Tık) | Bölgeden çıkmadan 3D ok koy (boş haritada sağ tık yine uzaklaştırır) |
| **Keşif pini (Dünya Haritası)** | Sol tık / Shift+Tık | 3D ok koy veya kaldır / En yakın keşif noktasına yönlendir |
| **Meslek / Zindan / Uçuş pini** | Sol tık | 3D ok koy |
| **Zindan girişi, Dungeon Journal yüklüyse (Forever)** | Shift+Tık | O zindanın Dungeon Journal sayfasını aç |
| **Minimap, herhangi bir nokta ya da Questie ikonu** | Sağ tık | 3D oku oraya çevir (ikonda ikinci kez: kaldır) |
| **3D Navigasyon Oku (HUD)** | Sol tık / Shift+Tık / Sağ tık / Alt+Sürükle | Hedef haritası / En yakın keşif / Temizle / Taşı |
| **Ok ve Görev Süreleri, Düzenleme Modu'nda** | Kutuyu sürükle / Kutuya tıkla | Mıknatısla taşı, her düzen için ayrı yer / Boyut, ne zaman görünsün (sürelerde hizalama da), ayarlar |
| **Minimap düğmesi** | Sol tık / Sağ tık / Shift+Sol Tık / Sürükle | Haritayı ve paneli aç / En yakın keşif / Düğmeyi gizle / Minimap'in kenarında taşı |
| **Bölge Bilgi Çubuğu** | Sol tık / Shift+Tık | Paneli aç-kapa / En yakın keşif |
| **Bölge girişi (yeşil ok)** | Sol tık / Sağ tık | 3D ok koy veya kaldır / Yandaki bölgenin haritasını aç |
| **Gizli geçit** | Sol tık | 3D ok koy veya kaldır (kıta haritasında sol tık bölgesini açar, sağ tık oku koyar) |
| **Çubuktaki Keşif simgesi (`16/26`)** | Sol tık | Keşif noktalarını aç / gizle (gizliyken soluklaşır) |
| **Çubuktaki mağara simgesi (`29`)** | Sol tık | Geçitleri ve tünelleri haritada ve Minimap'te aç / gizle (gizliyken soluklaşır) |

---

## Komutlar

| Komut | Alternatif (EN) | İşlev |
|---|---|---|
| `/nf` veya `/navigatorforever` | — | Haritayı ve Navigator Forever panelini aç/kapat |
| `/nf gorev` | `/nf quests` | **Görevler** sekmesini aç |
| `/nf zindan [ad]` | `/nf dungeon` | Yüklüyse **Dungeon Book Forever**'ı aç veya tanıtım kartını göster |
| `/nf meslek` | `/nf prof` | **Meslekler (150/225+)** sekmesini aç |
| `/nf ayar` | `/nf settings` | **Ayarlar** sekmesini aç |
| `/nf siradaki` | `/nf next` | En yakın açılmamış keşif noktasına yönlendir |
| `/nf tur` | `/nf tour` | Otomatik Sıradaki Keşif Turunu aç/kapat |
| `/nf durum` | `/nf status` | Bölge keşif % ve görev özetini sohbete yaz |
| `/nf sis` | `/nf fog` | İsteğe bağlı harita sisi kaldırmayı aç/kapat |
| `/nf nokta` | `/nf pins` | Keşif noktalarını aç/kapat |
| `/nf minimap` | — | Minimap düğmesini göster / gizle |
| `/nf ikon [ad]` | `/nf icon` | Keşif ikonunu değiştir (`pusula`, `durbun`, `mavi`, `altin`) |
| `/nf stil [ad]` | `/nf style` | 3D navigasyon oku stilini değiştir (`altin`, `mizrak`, `kanat`, `kristal`, `obsidyen`, `sancak`, `buzul`, `ejder`, `pusula`) |
| `/nf way X Y [etiket]` | `/nf yol` | Özel koordinata waypoint koy (TomTom yoksa `/way` de çalışır) |
| `/nf temizle` | `/nf clear` | Aktif hedefi ve Blizzard pinini temizle |
| `/nf ok pusula\|tomtom` | `/nf arrow compass\|tomtom` | Yolu Navigator pusulası ya da TomTom oku göstersin (TomTom yüklü olmalı) |
| `/nf dil tr\|en` | `/nf lang` | Türkçe / İngilizce dil değiştir |
| `/nf harf` | `/nf letters` | Gerçek Türkçe harfler (`ş ğ ı`) / font uyumlu harfler (`s g i`) |
| `/nf sure` | `/nf timer` | Süre testi: Görev Günlüğündeki ilk iki göreve sahte süreler (1:30 ve 45:00) verir; süreli görev olmadan geri sayımı ve süre penceresini görmek için. Tekrar yazınca kapanır |
| `/nf sifirla` | `/nf reset` | Harita ölçeği, Bilgi Çubuğu boyutu, okun ve Görev Sürelerinin boyutu ile Dünya Haritası, ok ve Görev Sürelerinin konumunu (her düzende) sıfırla |

---

## Kurulum

1. Güncel `NavigatorForever-0.7.0.zip` dosyasını indir (veya CurseForge üzerinden kur).
2. `NavigatorForever` klasörünü oyun dizinindeki `Interface\AddOns\` içine çıkar:
   - WoW Forever: `...\World of Warcraft\_forever_\Interface\AddOns\NavigatorForever`
   - Classic Era: `...\World of Warcraft\_classic_era_\Interface\AddOns\NavigatorForever`
3. Oyunu yeniden başlat veya `/reload` yaz.
4. İsteğe bağlı: **Görevler** sekmesi için [Questie](https://www.curseforge.com/wow/addons/questie)'yi ve görsel Zindan Kitabı, boss/trash ganimetleri, görev zincirleri ile kompakt takipçi için kardeş eklentimiz **Dungeon Book Forever**'ı kurabilirsin.

Arayüz İngilizce başlar (Türkçe istemcide Türkçe). Türkçe için `/nf dil tr` yaz; seçim kaydedilir.

## Destek

Navigator Forever ücretsizdir. İşinize yaradıysa geliştirmeye
[Buy Me a Coffee](https://buymeacoffee.com/plusworks) üzerinden destek olabilirsiniz.

## Lisans

Düzenleme Modu'ndaki kutular, Adrian L Lange'nin [LibEditMode](https://github.com/p3lim-wow/LibEditMode) kütüphanesini kullanır; değiştirilmeden, kendi
lisansıyla `NavigatorForever/libs/LibEditMode` içinde gelir (oradaki `LICENSE.txt`).

Tüm hakları saklıdır: bkz. [LICENSE](LICENSE). Navigator Forever'ı kullanmak ücretsizdir, kaynağı da okunabilir; ama kodu ve
yol ağı izin almadan başka eklentilere kopyalanamaz, başka yerlere yüklenemez. 0.4.1'e kadarki sürümler MIT lisansıyla
yayımlandı ve öyle kalır.
