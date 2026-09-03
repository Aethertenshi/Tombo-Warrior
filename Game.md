# Tombo-Warrior

## Ringkasan Game

**Tombo-Warrior** adalah game horror 2.5D dengan tampilan raycaster retro yang mengambil inspirasi dari suasana backrooms dan permainan seperti *DOORS*. Pemain terjebak di rangkaian ruangan misterius dan harus memilih pintu untuk menentukan nasibnya.

Setiap pilihan menciptakan *chain reaction*. Memilih pintu yang benar membawa pemain semakin dekat ke jalan keluar. Memilih pintu yang salah memberikan hukuman dan membawa pemain semakin dekat ke pertarungan boss. Pintu yang benar dapat dikenali melalui petunjuk visual, tetapi petunjuk tersebut tidak ditampilkan secara terang-terangan. Ketika monster mengejar atau susunan pintu hampir berubah, pemain harus mengamati dan mengambil keputusan dengan cepat.

Game memiliki dua jalur penyelesaian:

1. Menemukan jalan keluar dan berhasil melarikan diri.
2. Mencapai boss, bertarung, dan mengalahkannya.

Kedua jalur dapat menghasilkan kemenangan. Jalur escape menguji ketelitian dan konsistensi pemain, sedangkan jalur boss menguji keberanian, persiapan, dan kemampuan bertarung.

---

## Identitas Game

- **Genre:** Horror, action, exploration, dan decision-making.
- **Perspektif:** First-person 2.5D melalui software raycasting.
- **Tema utama:** Chain reaction.
- **Suasana:** Sepi, asing, sempit, tidak aman, dan penuh tekanan.
- **Target pengalaman:** Pemain mengamati lingkungan, meragukan pilihannya, lalu mengambil keputusan di bawah tekanan waktu dan ancaman monster.
- **Target platform awal:** PC dengan keyboard dan mouse.

---

## Pilar Desain

### 1. Setiap pilihan memiliki konsekuensi

Pintu bukan sekadar alat berpindah ruangan. Setiap pintu mengubah posisi progres pemain, tingkat bahaya, peluang encounter, dan kualitas persiapan untuk bagian berikutnya.

### 2. Petunjuk dapat dipelajari

Pintu yang benar dan salah mempunyai perbedaan visual yang konsisten. Pemain yang memperhatikan lingkungan dapat membuat keputusan yang lebih baik. Hasil tidak boleh terasa seperti tebakan acak tanpa informasi.

### 3. Tekanan mengganggu pengamatan

Monster, suara, timer, dan perubahan ruangan memaksa pemain berpikir cepat. Kesulitan berasal dari usaha membaca petunjuk dalam keadaan panik, bukan dari menyembunyikan aturan permainan.

### 4. Bahaya menawarkan kekuatan

Semakin dekat pemain dengan boss, semakin berbahaya situasinya, tetapi semakin bagus pula kemungkinan loot yang diperoleh. Pemain yang terseret menuju boss masih memiliki kesempatan mempersiapkan diri dan memenangkan pertarungan.

---

## Core Gameplay Loop

Alur permainan utama berlangsung sebagai berikut:

1. Pemain memasuki sebuah ruangan baru.
2. Pemain menjelajahi ruangan dan mencari pintu-pintu yang tersedia.
3. Pemain mengamati kondisi setiap pintu untuk memperkirakan pintu yang benar.
4. Pemain dapat mencari dan membuka peti jika ruangan memilikinya.
5. Timer ruangan terus berjalan dan monster dapat muncul atau mengejar pemain.
6. Pemain memilih dan memasuki salah satu pintu.
7. Game menentukan apakah pintu tersebut benar atau salah.
8. Nilai level berubah menuju escape atau boss dan efek konsekuensinya dijalankan.
9. Ruangan berikutnya dibuat berdasarkan level baru.
10. Siklus berulang sampai pemain escape, bertemu boss, atau mati.

---

## Sistem Level: Escape dan Boss

Level bukan nomor stage biasa. Level menunjukkan seberapa dekat pemain dengan salah satu dari dua tujuan permainan.

```text
ESCAPE <- -3 <- -2 <- -1 <- 0 -> +1 -> +2 -> +3 -> BOSS
						  posisi awal
```

- Nilai negatif berarti pemain semakin dekat dengan escape.
- Nilai positif berarti pemain semakin dekat dengan boss.
- Pemain memulai permainan pada level `0`.
- Memilih pintu benar mengurangi level sebesar satu.
- Memilih pintu salah menambah level sebesar satu dan memberikan punishment.
- Pada batas escape, jalan keluar harus muncul.
- Pada batas boss, encounter boss harus terjadi.

Batas `-3` dan `+3` adalah nilai awal untuk prototipe dan dapat diubah setelah playtest. Encounter boleh muncul lebih awal berdasarkan probabilitas level, tetapi kedua batas harus menjamin hasil agar permainan tidak berlarut-larut akibat RNG.

### Probabilitas berdasarkan level

Level memengaruhi isi ruangan berikutnya:

- Semakin dekat ke escape, semakin besar peluang munculnya jalan yang aman atau tanda-tanda jalan keluar.
- Semakin dekat ke boss, semakin besar peluang munculnya monster, ruangan berbahaya, loot kuat, dan tanda kehadiran boss.
- Level `0` menjadi wilayah netral dengan campuran encounter aman dan berbahaya.

Rumus probabilitas final ditentukan melalui playtest. Sistem harus tetap mudah disetel melalui data atau konstanta terpusat, bukan angka yang tersebar di banyak script.

---

## Sistem Pintu

Setiap ruangan memiliki beberapa pintu. Sebagian pintu benar dan sisanya salah. Identitas dan posisi pintu diacak untuk setiap ruangan atau ketika timer melakukan *reroll*.

### Pintu benar

Pintu benar membawa pemain satu level lebih dekat ke escape. Secara visual, pintu ini relatif lebih utuh dan memiliki lebih sedikit tanda bahaya, tetapi tidak boleh terlihat seperti jawaban yang ditandai secara eksplisit.

Contoh petunjuk visual:

- Permukaan lebih bersih atau lebih utuh.
- Retakan lebih sedikit.
- Tidak memiliki bekas cakar yang mencolok.
- Bingkai lebih rapi.
- Warna atau pencahayaan sedikit lebih stabil.
- Suara dari balik pintu lebih tenang.

### Pintu salah

Pintu salah membawa pemain satu level lebih dekat ke boss dan langsung memicu punishment.

Contoh petunjuk visual:

- Retak, rusak, atau berubah bentuk.
- Memiliki bekas cakar atau noda aneh.
- Pencahayaan di sekitarnya berkedip.
- Mengeluarkan suara yang tidak wajar.
- Gagang atau bingkai terlihat tidak stabil.

### Prinsip keterbacaan

- Petunjuk harus halus, tetapi konsisten.
- Pintu benar tidak selalu harus terlihat sempurna.
- Pintu salah tidak semuanya memakai kerusakan yang sama.
- Jarak pandang, fog, dan pencahayaan boleh membuat pengamatan lebih sulit, tetapi tidak boleh menghilangkan seluruh informasi.
- Setelah beberapa percobaan, pemain seharusnya mampu memahami pola tanpa membaca tutorial panjang.

### Reroll pintu

Setiap ruangan memiliki timer. Ketika timer habis:

1. Game memilih ulang pintu mana yang benar.
2. Indikasi visual setiap pintu diperbarui agar sesuai dengan status barunya.
3. Lokasi pintu benar dapat berpindah.
4. Pemain menerima peringatan audio dan visual singkat sebelum perubahan terjadi.

Reroll menciptakan tekanan, tetapi tidak langsung menghukum pemain. Pemain masih dapat mengamati ulang pintu setelah perubahan. Durasi timer menjadi parameter balancing dan dapat semakin pendek di level berbahaya.

---

## Chain Reaction

Tema chain reaction diwujudkan melalui hubungan antarsistem, bukan hanya melalui cerita.

### Rangkaian pilihan benar

```text
Pintu benar
-> level turun
-> ruangan cenderung lebih aman
-> peluang menemukan jalan keluar meningkat
-> loot cenderung lebih sederhana
-> pemain semakin dekat dengan escape
```

### Rangkaian pilihan salah

```text
Pintu salah
-> punishment aktif
-> level naik
-> ancaman dan peluang monster meningkat
-> loot yang dapat ditemukan semakin kuat
-> boss semakin mungkin muncul
```

Dengan demikian, kesalahan tidak langsung mengakhiri permainan. Kesalahan mengubah jalur permainan dan menimbulkan konsekuensi lanjutan. Pemain dapat beradaptasi, mengumpulkan perlengkapan, lalu mencoba bertahan dalam jalur boss.

---

## Punishment

Memilih pintu salah harus terasa jelas dan berdampak, tetapi tetap memberi kesempatan untuk pulih. Punishment dapat dipilih berdasarkan level dan kondisi pemain.

Jenis punishment yang dapat digunakan:

- Monster muncul atau langsung mulai mengejar.
- Pemain menerima sedikit damage.
- Timer ruangan berikutnya menjadi lebih singkat.
- Visibilitas berkurang sementara.
- Suara palsu mengganggu kemampuan membaca pintu.
- Ruangan berikutnya memiliki lebih banyak pintu salah.

Untuk MVP game jam, gunakan satu punishment utama terlebih dahulu: **monster muncul dan mengejar pemain**. Variasi punishment ditambahkan setelah core loop stabil.

---

## Ruangan dan Procedural Generation

Setiap transisi pintu membawa pemain ke ruangan baru. Ruangan dapat dibuat secara prosedural atau dipilih dari kumpulan template yang sudah disiapkan.

Setiap ruangan minimal memiliki:

- Posisi spawn pemain yang aman.
- Beberapa pintu yang dapat dijangkau.
- Setidaknya satu pintu benar.
- Ruang yang cukup untuk membaca kondisi pintu.
- Jalur navigasi yang tidak terhalang.
- Posisi spawn monster yang tidak langsung menabrak pemain.

Isi opsional ruangan:

- Peti.
- Monster.
- Tempat berlindung atau jalur memutar.
- Dekorasi sebagai petunjuk lingkungan.
- Efek audio atau visual khusus.

Generator harus memastikan pemain tidak muncul di dalam dinding, pintu tidak terblokir, dan semua pintu dapat dicapai.

---

## Monster

Monster berfungsi sebagai sumber tekanan utama. Tujuannya bukan hanya melukai pemain, tetapi juga mengurangi waktu dan ketenangan pemain ketika membaca pintu.

Perilaku dasar monster:

1. Muncul berdasarkan encounter atau punishment.
2. Mendeteksi dan mengejar pemain.
3. Menavigasi ruangan tanpa menembus dinding.
4. Menyerang ketika berada dalam jarak dekat.
5. Dapat dihindari, diperlambat, atau dilawan bergantung pada perlengkapan pemain.

Pada MVP, cukup gunakan satu tipe monster pengejar. Variasi kecepatan, pola serangan, dan tipe monster ditambahkan setelah sistem utama selesai.

---

## Peti, Senjata, dan Loot

Sebagian ruangan memiliki peti. Isi peti dipengaruhi oleh level pemain.

- Dekat escape: loot sederhana, misalnya pentungan, pemulihan kecil, atau alat sekali pakai.
- Area netral: senjata dan resource tingkat menengah.
- Dekat boss: peluang senjata kuat dan pemulihan besar meningkat.

Sistem ini menciptakan pertukaran yang disengaja:

- Jalur escape relatif aman, tetapi pemain tidak banyak memperoleh kekuatan.
- Jalur boss lebih berbahaya, tetapi memberi peluang persiapan tempur yang lebih baik.
- Pemain yang terlalu cepat terdorong ke boss mungkin tetap belum sempat memperoleh perlengkapan ideal.

Peti tidak harus muncul di setiap ruangan. Loot harus membantu pemain menghadapi konsekuensi pilihannya tanpa menghilangkan rasa terancam.

### Senjata MVP

Untuk versi game jam, cukup sediakan:

- Satu senjata jarak dekat dasar, seperti pentungan.
- Satu senjata yang lebih kuat untuk area dekat boss.
- Sistem damage dan cooldown serangan sederhana.

---

## Boss Fight

Boss merupakan akhir dari jalur bahaya dan tetap dapat dikalahkan. Memasuki boss fight bukan kondisi kalah otomatis.

Syarat desain boss:

- Serangannya memiliki tanda yang dapat dibaca.
- Arena memberi ruang untuk bergerak dan menghindar.
- Boss dapat dikalahkan dengan perlengkapan dasar, tetapi jauh lebih sulit.
- Loot dari jalur berbahaya meningkatkan peluang kemenangan.
- Kemenangan atas boss menampilkan ending yang berbeda dari ending escape.

Untuk MVP, boss cukup memiliki:

- Health.
- Gerakan mengejar atau menjaga jarak.
- Satu serangan utama.
- Satu fase tambahan ketika health rendah.
- Kondisi kemenangan yang jelas.

---

## Kondisi Menang dan Kalah

### Menang melalui escape

Pemain mencapai batas escape, menemukan pintu keluar khusus, lalu berhasil melewatinya.

### Menang melalui boss

Pemain mencapai encounter boss dan mengalahkan boss dalam pertarungan.

### Kalah

Pemain kalah ketika health mencapai nol, baik karena monster, boss, maupun punishment lain.

Setelah permainan berakhir, layar hasil sebaiknya menampilkan jalur yang ditempuh, jumlah pintu benar dan salah, level terakhir, serta waktu permainan.

---

## Informasi untuk Pemain

UI harus tetap minimal agar atmosfer horror tidak terganggu.

Informasi yang dapat ditampilkan:

- Health pemain.
- Senjata aktif.
- Indikasi timer ruangan secara visual atau audio.
- Efek samar yang menunjukkan arah progres tanpa memperlihatkan angka level secara langsung.

Nilai level Escape-Boss sebaiknya disembunyikan dari pemain pada permainan normal. Perubahan level dikomunikasikan melalui suasana:

- Dekat escape: ruangan sedikit lebih stabil, suara lebih tenang, dan tanda jalan keluar mulai muncul.
- Dekat boss: warna lebih gelap, suara berat, gangguan visual meningkat, dan lingkungan semakin rusak.

Angka level boleh ditampilkan pada mode debug untuk membantu pengembangan dan balancing.

---

## Arah Visual

- Raycaster retro dengan resolusi horizontal rendah.
- Lingkungan backrooms yang familiar tetapi tidak nyaman.
- Fog dan pencahayaan membatasi jarak pandang.
- Tekstur pintu membawa informasi gameplay penting.
- Distorsi analog digunakan sebagai aksen, bukan sampai menutupi petunjuk.
- Area dekat escape terasa lebih stabil tanpa menjadi benar-benar aman.
- Area dekat boss terasa semakin rusak, gelap, dan agresif.

Minimap hanya digunakan sebagai alat debug selama pengembangan. Versi permainan final sebaiknya menyembunyikan minimap agar eksplorasi dan ketegangan tetap terjaga.

---

## Arah Audio

Audio membantu pemain membaca ancaman dan kondisi pintu.

- Ambient dengung ruangan yang berubah mengikuti level.
- Langkah kaki pemain dan monster.
- Suara khas untuk pintu benar dan salah, tetapi tetap samar.
- Peringatan sebelum pintu diacak ulang.
- Musik atau lapisan suara tambahan ketika mendekati boss.
- Suara yang lebih tenang dan terbuka ketika mendekati escape.

Petunjuk audio harus mendukung petunjuk visual, bukan selalu memberikan jawaban pasti sendiri.

---

## Kontrol Dasar

- `W/S`: bergerak maju dan mundur.
- `A/D`: bergerak ke samping.
- Mouse: melihat ke kiri dan kanan.
- `Shift`: berlari.
- Klik kiri: menyerang atau menggunakan senjata.
- `E`: berinteraksi dengan pintu dan peti.
- `Esc`: membuka menu atau melepas mouse.

Kontrol dapat disesuaikan selama implementasi, tetapi interaksi pintu sebaiknya disengaja agar pemain tidak memilih pintu secara tidak sengaja ketika hanya melewatinya.

---

## Struktur Sistem yang Disarankan

### Game state

Menyimpan:

- Level Escape-Boss saat ini.
- Health dan perlengkapan pemain.
- Jumlah pilihan benar dan salah.
- Status permainan: bermain, escape, boss fight, menang, atau kalah.

### Room director

Bertanggung jawab untuk:

- Memilih atau membuat ruangan baru.
- Menempatkan pintu dan menentukan pintu benar.
- Mengatur timer dan reroll pintu.
- Memilih encounter berdasarkan level.
- Menempatkan peti dan monster.

### Door data

Setiap pintu menyimpan:

- Posisi.
- Status benar atau salah.
- Variasi visual.
- Tujuan transisi.
- Status dapat digunakan atau tidak.

### Encounter director

Memilih punishment, monster, loot, atau boss berdasarkan level dan kondisi pemain. Semua probabilitas perlu disimpan secara terpusat agar mudah diseimbangkan.

---

## Prioritas MVP Game Jam

### Wajib

1. Raycasting, movement, dan collision yang stabil.
2. Satu ruangan dengan beberapa pintu.
3. Pintu benar dan salah dengan petunjuk visual.
4. Level Escape-Boss yang berubah setelah memilih pintu.
5. Transisi menuju ruangan baru.
6. Timer dan reroll status pintu.
7. Satu monster pengejar sebagai punishment.
8. Health dan kondisi kalah.
9. Satu senjata dasar.
10. Satu ending escape dan satu boss yang dapat dikalahkan.

### Jika waktu cukup

- Peti dan beberapa tier loot.
- Variasi template ruangan.
- Lebih dari satu monster.
- Beberapa jenis punishment.
- Efek analog horror tambahan.
- Statistik hasil permainan.

### Di luar scope awal

- Banyak jenis boss.
- Sistem inventory kompleks.
- Cerita bercabang panjang.
- Multiplayer.
- Procedural generation tanpa batas.
- Sistem crafting atau upgrade yang besar.

---

## Urutan Implementasi

1. Pertahankan raycaster dan controller yang sudah berjalan.
2. Ubah portal dua-map menjadi sistem pintu berbasis data.
3. Tambahkan state level Escape-Boss.
4. Buat satu template ruangan yang dapat direset setelah memilih pintu.
5. Implementasikan status pintu benar/salah dan indikasi visualnya.
6. Implementasikan timer serta reroll pintu.
7. Hubungkan pilihan pintu dengan perubahan level dan punishment.
8. Tambahkan health, serangan, dan damage.
9. Tambahkan encounter monster dan peti.
10. Implementasikan escape dan boss fight.
11. Lakukan playtest, balancing, lalu polishing visual dan audio.

---

## Kriteria Core Loop Selesai

Core loop dianggap berhasil ketika:

- Pemain dapat membedakan pintu melalui pengamatan, walaupun tidak selalu langsung yakin.
- Pemain memahami bahwa pilihannya mengubah arah permainan.
- Pintu benar membawa progres menuju escape.
- Pintu salah memberi punishment dan membawa progres menuju boss.
- Timer membuat pemain merasa tertekan tanpa membuat keputusan terasa mustahil.
- Monster meningkatkan kepanikan ketika memilih pintu.
- Escape dapat dicapai.
- Boss dapat ditemui dan dikalahkan.
- Satu sesi permainan memiliki awal, perkembangan, dan akhir yang jelas.

---

## Ringkasan Satu Kalimat

**Tombo-Warrior adalah game horror raycaster tentang membaca petunjuk pintu di bawah tekanan, ketika setiap pilihan memicu rangkaian konsekuensi yang membawa pemain menuju jalan keluar atau pertarungan boss.**
