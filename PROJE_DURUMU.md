# Osmanlı Hafıza Sarayı — Proje Durumu

## Genel durum

Uygulama Godot 4.x GDScript ile yazılmıştır. Harici model, PBR doku, portre/tuğra görseli veya ses dosyası zorunluluğu yoktur. Forward+ ve Mobile renderer ayarları bulunur; SDFGI isteğe bağlı olarak açılıp kapanabilir. Arayüz, levhalar ve kullanıcı metinleri Turkish'tir.

## Faz 1: Temel altyapı

**Durum:** Tamamlandı; statik kontroller yapıldı.

- `project.godot`: Godot 4 proje ayarı, ana sahne, autoload sırası, Forward+/Mobile renderer ve fizik katmanları.
- `data/sultans.json`: ID 1–36, kod `01`–`36`, kronolojik padişah kayıtları, beş dönem ve koridor tarafları.
- `scripts/autoload/GameManager.gd`: Ayarlar, giriş eylemleri, fade sahne geçişleri, UI/mouse durumu ve bekleyen Sultan geçişi.
- `scripts/autoload/LociManager.gd`: 109 Loci anahtarı, `user://loci_save.json`, notlar, durumlar ve Leitner sistemi.
- `scripts/autoload/AudioManager.gd`: `AudioStreamWAV` ile üretilen ambiyans, şömine, adım, kapı ve zil sesleri.
- `scripts/autoload/DayNightController.gd`: Sabah, Gündüz, Akşamüstü ve Gece ışık/gökyüzü önayarı.
- `.gitignore`: `.godot/` ve işletim sistemi dosyalarının repo dışında tutulması.

Veri kuralları:

- Tek ID sol, çift ID sağ; her iki tarafta 18 oda vardır.
- Dönem değerleri yalnızca `kurulus`, `yukselme`, `duraklama`, `gerileme`, `dagilma` olabilir.
- Loci anahtarları: her padişah için `portrait`, `left`, `right`; ayrıca `study_niche_L2`. Toplam 109 benzersiz anahtar.
- Leitner aralıkları: 1, 3, 7, 14 ve 30 gün.

## Faz 2: Player, etkileşim ve UI

**Durum:** Tamamlandı; bileşenler ana sahneye bağlandı.

- `scripts/player/PlayerController.gd` ve `scenes/Player.tscn`: CharacterBody3D hareketi, Shift koşu, fare bakışı, adım sesleri, kamera ve 3.5 m raycast.
- `scripts/interactables/Interactable.gd`: Loci, masa, indeks, kapı ve şömine etkileşim arayüzü.
- `scripts/ui/UIController.gd` ve `scenes/UI.tscn`: HUD, crosshair, Loci notu, çalışma merkezi, quiz, indeks, Pomodoro ve pause/ayarlar.
- Player Layer 3, dünya/mobilya Layer 1, etkileşimli objeler Layer 2; raycast mask `3` ile Layer 1 ve 2’yi tarar.
- UI açıkken fare görünür, oyuncu/kamera girdisi kilitlenir; kapanınca fare tekrar capture edilir.

Kontroller: WASD/oklar, Shift, fare, E, Tab, Q, T, M ve Esc.

## Faz 3: GrandStudyRoom

**Durum:** Şema, prosedürel mimari/mobilya ve çalışma odası etkileşimleri tamamlandı.

- `data/grand_study_room.json`: Oda ölçüsü, PBR malzemeleri, kemer tavan, avizeler, duvarlar, pencereler, şömine, mobilyalar ve çevre aydınlatması şeması.
- `scripts/builders/ProceduralFactory.gd`: Ortak mesh, collision, malzeme, dokulu yüzey, Label3D, Area3D, navmesh ve ışık üretimi.
- `scripts/builders/StudyFurnitureBuilder.gd`: Masa, sandalye, koltuk, konsol, sehpa, küre, kitaplık, L2 niş ve küçük eserler.
- `scripts/builders/GrandStudyRoomBuilder.gd`: JSON alanlarını okuyarak çalışma odasını oluşturur; referans kamera ve oyuncu başlangıcını bağlar.
- `scenes/GrandStudyRoom.tscn` ve `scenes/Main.tscn`: Çalışma odası, Player ve UI canlı bağlantıları.
- Şömine ateşi/parçacıkları ve ışığı `FireplaceFX` ile canlıdır; E ile açılıp kapanır ve sesle senkronize olur.
- Masa çalışma merkezini, küre Sultan indeksini, L2 niş `study_niche_L2` Loci’sini açar.
- Zemin için `NavigationRegion3D`, mimari/mobilya/kaideler için `StaticBody3D` kullanılır.

## Faz 4: PropLibrary ve SultanCorridor

**Durum:** 36 girilebilir odacık, beş dönem teması ve bütün eser anahtarları tamamlandı.

- `scripts/builders/PropLibrary.gd`: JSON’daki 14 eser anahtarının tamamı için prosedürel modeller: kılıç/kalkan/migfer, sancak, harita, ferman/rahle, top, külliye, divit, hat, çini, kadırga, nişân, küre, usturlap ve matbaa.
- `scripts/builders/ProceduralArt.gd`: Kodla üretilen desenler, portreler ve tuğralar; opsiyonel `assets/portraits/<kod>.jpg/.png` veya `<id>.jpg/.png`, yoksa `SubViewport` yakalamasıyla `ImageTexture`.
- `scripts/builders/SultanCorridorBuilder.gd`: 36 oda ve 109 Loci etkileşim noktasını veri dosyasından üretir.
- `scripts/interactables/LociLamp.gd`: Boş/Atandı/Öğrenildi durumlarını gri/amber/zümrüt olarak canlı günceller.
- `scenes/SultanCorridor.tscn`: Koridor, Player ve UI bağlantıları.

Koridor ölçüleri:

- Orta yürüme alanı: 6.4 m; koridor yüksekliği: 5.6 m.
- Güney holü: 5 m; kuzey holü: 3 m.
- Her yanda: 18 odacık; 18 Z adımında sol ve sağda çift odacık, toplam 36 oda.
- Oda içi: 6 × 5 × 6 m (X/Y/Z).
- Ortak bölme: 0.8 m; Z adımı: 6.8 m.
- Toplam koridor uzunluğu: yaklaşık 130.4 m; oda dış/karşı duvarları |X| = 9.2 m.
- Giriş kemeri: 3.4 × 3.8 m.
- Her odada portre + sol eser grubu + sağ eser grubu; JSON’daki dört eser modelinin tamamı gösterilir.
- Beş dönem için ayrı duvar, zemin, halı, aksen ve ışık paleti.
- Oda kapılarındaki boşluklar yürüyüşe açıktır; navmesh bölgeleri ve NavigationLink3D bağlantıları eklenmiştir.

## Faz 5: Sahne geçişleri, kayıtlar ve ayarlar

**Durum:** Canlı bağlantılar tamamlandı.

- Çalışma odası ↔ Sultan koridoru fade geçişleri ve bekleyen Sultan ışınlanması yeni sahne hazır olduktan sonra uygulanır.
- `user://loci_save.json`: not, anahtar kelime, Boş/Atandı/Öğrenildi durumu, tekrar sayıları ve Leitner tarihleri.
- `user://settings.json`: fare hassasiyeti, FOV, ayrı ses kanalları, müzik seçimi/açık-kapalı, sessizlik, ışık önayarı, SDFGI, Pomodoro ve tam ekran.
- Arka plan müziği autoload üzerinde sahne değişimlerinde devam eder; iki prosedürel parça ve `assets/music/` içindeki üç MP3 (`Ottoman Study`, `Scholar's Chamber`, `Sunlit Clue`) seçilebilir.
- Pause panelinde ana ses, müzik, ortam, yürüme, şömine ve kapı/zil efektleri için bağımsız seviyeler vardır.
- Ayarlar çalışan oyuncu, ses, ışık ve pencereye uygulanır; sıfırlama ve `user://` dışa aktarma desteklenir.
- Pomodoro odak/mola süreleri kalıcı ayarlardır.
- Quiz; mekân→bilgi ve bilgi→mekân modları, tüm/vakti gelen/dönem/not filtreleri ve çalışma odası Loci’sini destekler.
- Loci kayıtları ilk açılışta 109 boş anahtarla hazırlanır; sıfırlama boş şablonları yeniden oluşturur.

## Faz 6: Doğrulama

Yapılan kontroller:

- 18 GDScript dosyası `gdtoolkit 4.8.0` `gdparse`, `gdlint` ve 4 boşluklu `gdformat --check` kontrollerinden geçti.
- `data/sultans.json`: 36 kayıt, sıralı ID/kod, geçerli dönemler ve 18/18 taraf dağılımı doğrulandı.
- 109 benzersiz Loci anahtarı doğrulandı.
- 14 eser anahtarının tamamının `PropLibrary.gd` içinde karşılığı var.
- Koridor sabitleri ve Z aralıkları statik olarak kontrol edildi: ilk oda 5–11 m, son oda 120.6–126.6 m, toplam uzunluk yaklaşık 130.4 m.
- `data/grand_study_room.json` yaprak alanlarının builder tarafından okunduğunu kontrol eden statik tarama temiz.
- Sahne dosyalarındaki `res://` referansları mevcut dosyalara işaret ediyor.
- `git diff --check` temiz.

**Motor runtime sınırı:** Bu çalışma ortamında Godot CLI/binary bulunmuyor. Bu nedenle `--headless --quit` veya gerçek renderer ile çalışma testi yapılamadı; yukarıdaki başarılar statik parse/lint ve veri/referans kontrolleridir. Godot 4.x ile proje import edildikten sonra ana sahne çalıştırılarak runtime doğrulaması yapılmalıdır.
