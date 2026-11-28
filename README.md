# Rock Skippin

Godot 4 ile yapılmış, iOS ve Android için bir taş sektirme oyunu.

## Nasıl oynanır

Ekrana dokun, parmağını geri çek (sapan gibi) ve bırak. Taş suya ne kadar yatay ve hızlı girerse o kadar çok seker.

- Yeşil nişan noktaları: taş sekecek. Kırmızı: çok dik, batacak.
- İlk temasta çok yatay girersen **MÜKEMMEL!** olur, ağır çekim ve hız bonusu gelir.
- 5 / 10 / 15 sekme = 1 / 2 / 3 yıldız.

## Çalıştırma

1. [Godot 4](https://godotengine.org/download) (standart sürüm, .NET değil) kur.
2. Godot'yu aç, **Import** ile bu klasördeki `project.godot` dosyasını seç.
3. **F5** (Mac'te **Cmd+B**) ile oyunu başlat. Masaüstünde fare dokunma gibi çalışır.

## Proje yapısı

- `scenes/main.tscn`: ana sahne
- `scripts/main.gd`: oyun döngüsü, fizik, kamera, efektler, arayüz
- `scripts/levels.gd`: seviye verileri (renkler, taş şekli, yıldız hedefleri)
- `scripts/*.gd`: tepe, bulut, kıyı, taş, halka, nişan ve yıldız çizimleri
- `shaders/`: gökyüzü ve su shader'ları

Bütün görseller kodla çiziliyor, hazır ya da yapay zekâ ile üretilmiş görsel yok.
