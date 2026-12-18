# Osmanlı Hafıza Sarayı

Godot 4.x ile harici model, PBR doku, portre/tuğra görseli veya ses dosyası gerektirmeden çalışan prosedürel 3D eğitim uygulaması. Forward+ ve Mobile renderer’lar için yapılandırılmıştır; SDFGI isteğe bağlıdır.

## Çalıştırma

1. Godot 4.2 veya daha yeni bir sürümüyle `project.godot` dosyasını açın.
2. İlk açılışta projeyi import edin; ardından `Main.tscn` ile oyunu çalıştırın.
3. `Main.tscn` ve `GrandStudyRoom.tscn` çalışma odasını, `SultanCorridor.tscn` ise 36 padişah odacığını açar.

## İçerik

- `data/sultans.json`: Osman Gazi’den VI. Mehmed Vahdeddin’e 36 padişah, beş dönem ve 14 eser anahtarı.
- `data/grand_study_room.json`: Çalışma odasının ölçü, malzeme, mobilya, aydınlatma ve kamera şeması.
- `scripts/builders/`: Oda, koridor, mobilya, eser, portre/tuğra ve PBR dokuları kodla üretir.
- `scripts/autoload/`: Oyun yönetimi, 109 Loci kaydı, prosedürel ses ve dört zaman önayarı.
- `scripts/player/`, `scripts/interactables/`, `scripts/ui/`: Birinci şahıs denetimi, etkileşimler ve Türkçe arayüz.

Koridor: 5 m orta yürüme alanı, 4 m giriş holü, her Z adımında sol ve sağda birer oda olmak üzere 18 adımda toplam 36 oda; 4.4 × 4.2 × 4.4 m oda içi, 0.8 m ortak bölme ve 5.2 m Z adımı. Toplam 108 Sultan Loci + 1 çalışma odası Loci = 109 nokta.

## Kontroller

- **WASD / oklar:** Hareket
- **Shift:** Koşu
- **Fare:** Bakış
- **E:** Etkileşim
- **Tab:** Sultan indeksi / hızlı geçiş
- **Q:** Mekân↔bilgi quiz’i
- **T:** Dört ışık önayarı arasında geçiş
- **M:** Sesi aç/kapat
- **Esc:** Panel kapatma veya duraklatma/ayarlar

Panel açıkken fare görünür ve oyuncu hareketi durur; panel kapanınca fare yeniden yakalanır.

## Ses ve müzik

`Esc` → pause/ayarlar panelinde ayrı kontroller bulunur:

- Ana ses ve genel sessizlik
- Arka plan müziği seçimi, müzik açık/kapalı ve müzik sesi
- Ortam/ambiyans, yürüme adımları, şömine ve kapı/zil efekti sesleri

Müzik autoload `AudioManager` üzerinde çalıştığı için çalışma odası ile koridor arasında devam eder. Seçim ve ses seviyeleri `user://settings.json` içinde saklanır. `assets/music/` içinde **Ottoman Study**, **Scholar's Chamber** ve **Sunlit Clue** MP3 parçaları bulunur; yeni müzikler de aynı klasöre eklenebilir. Ayrıntılar [`assets/music/README.md`](assets/music/README.md) dosyasında.

## Kayıtlar ve dışa aktarma

- Loci kayıtları: `user://loci_save.json`
- Ayarlar: `user://settings.json`
- Pause panelinden ayarlar ve Loci kayıtları `user://` içine dışa aktarılabilir; kayıtlar sıfırlanabilir.
- Loci notları, anahtar kelimeler, Boş/Atandı/Öğrenildi durumları ve 1/3/7/14/30 günlük Leitner aralıkları desteklenir.

Yalnızca `assets/portraits/<id>.png` varsa portre olarak yüklenir; yoksa kodla üretilen portre ve tuğra tuvali kullanılır.

## Doğrulama ve proje durumu

Güncel faz bazındaki dosyalar ve kontroller: [`PROJE_DURUMU.md`](PROJE_DURUMU.md).

Oyun için Godot skill’leri [`skills/`](skills/README.md) klasöründe saklanıyor.
