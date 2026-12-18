# Arka plan müzikleri

Bu klasöre `.ogg`, `.wav` veya `.mp3` uzantılı müzik dosyaları ekleyebilirsiniz. Projeye eklenen üç parça:

- `Ottoman Study.mp3`
- `Scholar's Chamber.mp3`
- `Sunlit Clue.mp3`

Dosyaları projeyi Godot editöründe import ettikten sonra:

1. `Esc` ile pause/ayarlar panelini açın.
2. **Arka plan müziği** listesinden bir parça seçin.
3. **Arka plan müziğini çal** anahtarını açık tutun.
4. **Müzik sesi** kaydırıcısıyla ayrı ses seviyesini ayarlayın.

`Saray Ambiyansı`, `Koridor Ezgisi` ve `Sessiz` seçenekleri her zaman kullanılabilir. Harici dosya zorunlu değildir. Müzik, çalışma odası ve koridor arasında sahne değişse de autoload `AudioManager` üzerinde çalmaya devam eder; kayıtlı seçim ve ses seviyeleri `user://settings.json` içine kaydedilir.
