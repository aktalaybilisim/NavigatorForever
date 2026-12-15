# Navigator Forever

**What is left in your zone, next to the World Map, and a 3D compass that takes you there.** For WoW Forever (1.60.1) and WoW Classic Era (1.15.9).

Navigator Forever adds a panel beside the World Map, drawn with the game's own Quest Log art. It shows what is left to do in the zone you are looking at: the quests you have not done, the discovery points you have not found, and where to train your professions past 150 and 225. Click one, or right-click / Shift-click a quest marker on the map, and a 3D arrow at the top of the screen points you straight there without cluttering the map with Blizzard's map pin.

## What it does

- **Quests tab** (needs Questie): only your faction's and shared zone quests you have not done, the ones in your Quest Log and the quest chains, with level, elite `+` / raid `R` tags, XP, money and reputation rewards, each name in the same difficulty colour as in the Quest Log. Finished active quests show `Complete` in green and a timed quest its time left, and hovering any row displays a Blizzard Quest Log-style tooltip with live objective progress. The list opens on your active quests in that zone, or on the ones you can pick up when you have none there. A quest you took in another zone is listed too when its objective or turn-in is on this map, with the zone it came from. The quests of a dungeon whose entrance is in the zone are there too, under a header with the dungeon's name and a `D` after the level, and while you are inside a dungeon or raid the panel automatically displays that instance's quests, level range, progress and entrance zone instead of an empty `Azeroth` world view. Crafting (`Craftsman's Writ`), Camping, Fishing, Cooking, First Aid, primary profession and your own Class quests appear in their own collapsible categories (`+`/`-`) on every zone and continent map, showing which zone each quest sends you to so one right-click opens that map and points the 3D arrow straight there. A quest you have not picked up opens a short summary: its rewards, where the giver and the turn-in are, and which quests come before and after it. One click sends the 3D arrow to the giver, to the first quest of the chain or to the turn-in. A tick box hides quests that are too low for you. Lightweight cached zone counts and progressive continent loading keep opening the World Map and switching continents instant and hitch-free.
- **Two-way Quest Focus, Questie Tracker menu & Quest Action Menu**: click the circular focus badge on any active quest (or `Shift+Left-click`) to sync Focus two-way with Questie Tracker and Blizzard Super Tracking — picking or focusing a quest in Questie Tracker automatically reveals, highlights and scrolls to it in the panel (and pins a `Focused quest | <Zone>` card at the top when viewing other maps). Right-clicking a quest in Questie Tracker adds `Navigator Forever: 3D Arrow`, `Show in Panel` and per-objective `3D Arrow` under `Objectives >`. Hovering any row in the panel reveals a `...` button (or `Ctrl+Right-click`) opening a Camelot menu with per-objective 3D Arrow shortcuts, Focus/Unfocus, Show on Map, Open in Quest Log, Link to Chat, Share Quest and Abandon Quest.
- **Quest timers**: a timed quest counts down in its row (`Time Left: 34:30`), and running quest timers also show with the map closed, in a small `Quest Timers` window in WoW Forever's own frame art: each quest's name over a bar drawn like the game's breath bar, emptying as the time runs out (blue, green once the quest is complete, red in its last minute). Drag it to move it; the button at its top right shrinks it to its title row with the time left, and brings it back. `/nf timer` shows it with made-up timers, so you can try it without a timed quest.
- **Right-click or Shift-click the World Map**: on a quest turn-in, an objective, a Questie icon (right-click), a blue quest area or a point of interest, our 3D arrow points there without zooming out of the zone or placing Blizzard's map pin. Right-clicking empty map terrain still zooms out normally. On WoW Forever with the Dungeon Journal addon, a Shift-click on a dungeon entrance opens that dungeon's page in Dungeon Journal.
- **Exploration**: a pin on every discovery point in all 45 WoW Forever zones (Zephras Isle, Riverglades, Shen'dralas and Mount Hyjal included) and all 41 Classic Era zones. The fog stays where you have not been; hovering a pin outlines only its area. Four pin styles to pick from. The explorer tour sends you to the nearest point you have not found, each time you find one.
- **Professions tab**: 35 trainers, book vendors and quest givers for 9 professions, Alliance, Horde and neutral: Expert (125-225), Artisan (225-300) and the specializations. By default it lists your own professions with your rank; 150 Book, 225+ Quest and All show every profession, so you can plan one you have not learned yet.
- **3D arrow**: an arrow that turns with you, drawn as a solid 3D piece, so you see at a glance whether the way is ahead, to the left, to the right or behind you. Eight looks to pick from (Crest, the default, Gold, Spear, Chevron, Crystal, Obsidian, Frost and Drake), or the bronze compass ring of earlier versions; pick one in Settings and it changes at once. Its centre is green when you face the target, gold when it is to your side and red when it is behind you. It shows the distance and how long the way takes at your speed, clears itself when you arrive (including inside towns or caves), hides in combat, and points to your corpse when you die.
- **TomTom**: if you use TomTom, Navigator Forever asks once whether its own compass or TomTom's arrow should show the way. You can change it in Settings.
- **Minimap**: the same pins (professions, discovery points, dungeons, Classic Era flight masters) on the Minimap, round or square, with tooltips; click one to go there, click it again to clear the arrow.
- **Zone plaque**: a bronze bar on the map with the zone's level range, the fishing skill it needs, your quest progress and how much of it you have explored. Left-click the discovery icon on the plaque to toggle discovery pins on or off without opening Settings. Drag the plaque anywhere and size it from 70% to 140%.
- **Dungeons**: entrance pins, the 9 new WoW Forever 1.60.1 dungeons included. They are off by default on WoW Forever, which draws its own entrances, and an entrance the game already shows is never drawn twice.

## What it does not do

It carries no Questie code or data: the Quests tab reads Questie while you play, and everything else works without it. It does not lift the fog from places you have not been unless you turn that on in Settings.

## Getting started

1. Install, log in and open the World Map (`M`). On WoW Forever the panel opens beside it; the round compass button on the map's left edge switches between the panel and the game's Quest Log.
2. Install Questie if you want the Quests tab.
3. Click a quest, a discovery point or a trainer in the panel, or Shift-click a quest marker on the map, and follow the compass.

`/nf` opens the panel on both clients, `/nf settings` the Settings tab, where every feature can be turned on or off, and `/nf style` changes the arrow's look. The interface is in English, or Turkish on a Turkish client (`/nf lang en`, `/nf lang tr`).

## Feedback

Bugs and ideas: https://github.com/aktalaybilisim/NavigatorForever/issues or the comments on this page.

Navigator Forever is free. If it helps you, you can support its development on [Buy Me a Coffee](https://buymeacoffee.com/plusworks).

---

## Türkçe

**Bölgede kalan işleriniz Dünya Haritası'nın yanında, sizi oraya götüren bir 3D pusulayla.** WoW Forever (1.60.1) ve WoW Classic Era (1.15.9) için.

Navigator Forever, Dünya Haritası'nın yanına oyunun kendi Görev Günlüğü görünümünde bir panel ekler. Baktığınız bölgede kalan işleri gösterir: yapmadığınız görevler, bulmadığınız keşif noktaları ve mesleklerinizi 150 ile 225'in üstüne nerede çıkaracağınız. Birine tıklayın ya da haritadaki bir görev işaretine sağ tık / Shift+Tık yapın; ekranın üstündeki 3D ok haritaya Blizzard'ın harita pinini bırakmadan sizi doğrudan oraya yönlendirir.

### Neler yapar

- **Görevler sekmesi** (Questie gerekir): yalnızca kendi fraksiyonunuzun ve ortak bölge görevleri, Görev Günlüğünüzdekiler ve görev zincirleri; seviye, elit `+` / raid `R` etiketleri, XP, para ve itibar ödülleriyle, her görevin adı Görev Günlüğü'ndeki zorluk rengiyle. Biten aktif görevlerde yeşil `Tamamlandı`, süreli görevde kalan süre yazar; üzerine gelince Blizzard Görev Günlüğü düzeninde canlı hedef ilerlemesini gösterir. Liste o bölgedeki aktif görevlerinizle açılır; orada aktif göreviniz yoksa alabileceğiniz görevlerle. Başka bir bölgede aldığınız görev de, hedefi ya da teslimi bu haritadaysa, geldiği bölgenin adıyla listelenir. Girişi o bölgede olan zindanların görevleri de listededir: zindanın adını taşıyan bir başlığın altında, seviyelerinin yanında bir `D` ile; ayrıca bir zindan veya baskın içindeyken haritayı açtığınızda boş `Azeroth` ekranı yerine bulunduğunuz zindanın adı, seviye aralığı, giriş bölgesi ve tüm görevleri otomatik olarak gösterilir. Zanaat (`Craftsman's Writ`), Kampçılık, Balıkçılık, Aşçılık, İlk Yardım, ana meslek ve kendi Sınıf görevleriniz her bölge ve kıta haritasında ayrı açılır-kapanır (`+`/`-`) kategorilerde görünür; her görevin hangi bölgede işi olduğu satırda yazar ve tek sağ tıkla harita o bölgeye geçip 3D ok hedefe döner. Almadığınız bir görev kısa bir özetle açılır: ödülleri, görevi verenin ve teslim yerinin nerede olduğu, öncesinde ve sonrasında hangi görevlerin geldiği. Tek tıkla 3D ok görevi verene, zincirin ilk görevine ya da teslim yerine döner. Bir onay kutusu size göre fazla düşük görevleri gizler. Hafif önbellekli bölge sayaçları ve kademeli kıta yüklemesi sayesinde Dünya Haritasını açmak ve kıtalar arası geçmek donmadan, anında gerçekleşir.
- **Çift yönlü Görev Odaklama, Questie Tracker menüsü ve Görev İşlem Menüsü**: aktif görevlerin solundaki odak rozetine tıklayarak (veya `Shift+Sol Tık` ile) Questie Tracker ve Blizzard Super Tracking ile çift yönlü odak senkronize edilir — Questie Tracker'dan bir göreve odaklanınca veya seçince panel otomatik olarak o görevi açar, vurgular ve satıra kaydırır (başka haritadayken üstte `Odaktaki görev | <Bölge>` kartı sabitlenir). Questie Tracker'da bir göreve sağ tıklayınca menüye `Navigator Forever: 3D Ok`, `Panelde Göster` ve `Objectives >` altında her hedef için `3D Ok` eklenir. Paneldeki herhangi bir görev satırında beliren `...` düğmesi (veya `Ctrl+Sağ Tık`) hedef bazlı 3D Ok kısayolları, Odakla/Odağı Kaldır, Haritada Göster, Görev Günlüğünde Aç, Sohbete Bağla, Paylaş ve Bırak seçeneklerini içeren Camelot menüsünü açar.
- **Görev süreleri**: süreli bir görev satırında geri sayar (`Kalan Süre: 34:30`); çalışan görev süreleri harita kapalıyken de WoW Forever'ın kendi çerçevesindeki küçük `Görev Süreleri` penceresinde görünür: her görevin adı ve altında oyunun nefes çubuğu gibi çizilen, süre bittikçe boşalan bir çubuk (mavi; görev tamamlanınca yeşil, son dakikada kırmızı). Pencere sürüklenerek taşınır; sağ üstteki düğme onu kalan süreyle yalnızca başlık satırına küçültür, tekrar basınca geri açar. `/nf sure` pencereyi sahte sürelerle gösterir, böylece süreli görev olmadan deneyebilirsiniz.
- **Haritada Sağ Tık veya Shift+Tık**: görev teslim yerine, hedefe, Questie ikonuna (sağ tık), mavi görev alanına ya da önemli bir noktaya tıklayınca bölgeden çıkmadan 3D ok oraya döner; haritaya Blizzard'ın harita pini konmaz. Boş haritada sağ tık yine normal şekilde bölgeden çıkar. WoW Forever'da Dungeon Journal eklentisi varsa zindan girişine Shift+Tık o zindanın Dungeon Journal sayfasını açar.
- **Keşif**: 45 WoW Forever bölgesinin (Zephras Isle, Riverglades, Shen'dralas ve Mount Hyjal dahil) ve 41 Classic Era bölgesinin her keşif noktasında bir iğne. Gitmediğiniz yerlerin sisi kalır; bir iğnenin üstüne gelince yalnızca onun alanı çizilir. Dört iğne görünümü vardır. Keşif turu, her nokta bulduğunuzda sizi bulmadığınız en yakın noktaya yollar.
- **Meslekler sekmesi**: 9 meslek için 35 eğitmen, kitap satıcısı ve görev veren; Alliance, Horde ve tarafsız: Expert (125-225), Artisan (225-300) ve uzmanlıklar. Varsayılan olarak kendi mesleklerinizi seviyenizle listeler; 150 Kitap, 225+ Görev ve Tümü her mesleği gösterir, böylece henüz öğrenmediğiniz bir mesleği de planlayabilirsiniz.
- **3D ok**: sizinle birlikte dönen, katı bir 3D parça gibi çizilmiş bir ok; yolun önünüzde mi, solunuzda mı, sağınızda mı, arkanızda mı olduğunu bir bakışta görürsünüz. Sekiz görünüm (varsayılan Sancak, ayrıca Altın, Mızrak, Kanat, Kristal, Obsidyen, Buzul ve Ejder) ya da önceki sürümlerin bronz pusula halkası; Ayarlar'dan birini seçin, hemen değişir. Ortası hedefe dönükken yeşil, hedef yanınızdayken altın, arkanızdayken kırmızıdır. Mesafeyi ve hızınızla yolun ne kadar süreceğini gösterir, varınca (şehir ve mağara içi alt haritalarda da) kendini temizler, savaşta gizlenir, ölünce cesedinizi gösterir.
- **TomTom**: TomTom kullanıyorsanız Navigator Forever bir kez sorar: yolu kendi pusulası mı göstersin, TomTom'un oku mu? Seçimi Ayarlar'dan değiştirebilirsiniz.
- **Minimap**: aynı iğneler (meslekler, keşif noktaları, zindanlar, Classic Era uçuş ustaları) Minimap'te de, yuvarlak ya da kare, ipuçlarıyla; birine tıklayınca oraya yönlendirir, yeniden tıklayınca oku kaldırır.
- **Bölge çubuğu**: haritada bölgenin seviye aralığını, gereken balıkçılık becerisini, görev ilerlemenizi ve ne kadarını keşfettiğinizi gösteren bronz bir çubuk. Çubuktaki keşif simgesine tek sol tıklayarak keşif iğnelerini Ayarlar'a girmeden anında açıp gizleyebilirsiniz. Çubuğu istediğiniz yere sürükleyin, %70 ile %140 arasında boyutlandırın.
- **Zindanlar**: giriş iğneleri, WoW Forever 1.60.1'in 9 yeni zindanı dahil. Girişleri kendisi çizen WoW Forever'da varsayılan olarak kapalıdır; oyunun zaten gösterdiği bir giriş iki kez çizilmez.

### Neleri yapmaz

İçinde Questie kodu ya da verisi yoktur: Görevler sekmesi oynarken Questie'yi okur, geri kalan her şey Questie olmadan çalışır. Ayarlar'dan açmadıkça gitmediğiniz yerlerin sisini kaldırmaz.

### Başlarken

1. Kurun, oyuna girin ve Dünya Haritası'nı açın (`M`). WoW Forever'da panel haritanın yanında açılır; haritanın sol kenarındaki yuvarlak pusula düğmesi panel ile oyunun Görev Günlüğü arasında geçiş yapar.
2. Görevler sekmesini istiyorsanız Questie'yi kurun.
3. Paneldeki bir göreve, keşif noktasına ya da eğitmene tıklayın veya haritadaki bir görev işaretine Shift+Tık yapın ve pusulayı izleyin.

`/nf` iki istemcide de paneli, `/nf ayar` her özelliğin açılıp kapatıldığı Ayarlar sekmesini açar; `/nf stil` okun görünümünü değiştirir. Arayüz İngilizce, Türkçe istemcide Türkçedir (`/nf dil tr`, `/nf dil en`).

### Geri bildirim

Hata ve öneriler: https://github.com/aktalaybilisim/NavigatorForever/issues ya da bu sayfanın yorumları.

Navigator Forever ücretsizdir. İşinize yaradıysa geliştirmeye [Buy Me a Coffee](https://buymeacoffee.com/plusworks) üzerinden destek olabilirsiniz.
