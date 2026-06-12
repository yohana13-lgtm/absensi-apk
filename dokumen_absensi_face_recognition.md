# 📄 DOKUMEN KEBUTUHAN & ARSITEKTUR SISTEM (UPDATED)
## Sistem Absensi Berbasis Face Recognition, Liveness, dan Multi-Lokasi Validation

---

# 1. LATAR BELAKANG

Sistem ini dikembangkan untuk mengatasi kelemahan absensi konvensional yang mudah dimanipulasi, khususnya pada:
- Penggunaan foto statis
- Manipulasi lokasi GPS
- Ketiadaan validasi identitas yang kuat

Pendekatan sistem mengadopsi:
- Face Recognition (biometrik)
- Liveness Detection (anti spoofing dasar)
- Multi-signal location validation (GPS + IP)

Dengan mempertimbangkan:
- Keterbatasan biaya (menggunakan solusi gratis/open-source)
- Kebutuhan menuju production
- Keterbatasan resource pengembangan

---

# 2. TUJUAN SISTEM

1. Memverifikasi identitas pengguna menggunakan face recognition
2. Memastikan kehadiran dilakukan di lokasi yang valid (radius ±100 meter)
3. Mencegah kecurangan berbasis foto (spoofing)
4. Mendeteksi anomali lokasi menggunakan kombinasi GPS dan IP
5. Menyediakan sistem absensi yang cukup aman tanpa over-engineering

---

# 3. RUANG LINGKUP SISTEM

## Fitur Utama:
- Capture foto real-time (kamera, bukan galeri)
- Face detection & face recognition
- Liveness detection (challenge-response)
- Pengambilan GPS (latitude & longitude)
- Validasi IP address (geolocation check)
- Validasi radius lokasi
- Penyimpanan data absensi
- Backend API terpusat

---

# 4. ARSITEKTUR SISTEM

## Arsitektur Hybrid (Microservice)

Flutter (Client)
   ↓
Node.js (API Backend)
   ↓
Python Service (ML - InsightFace)
   ↓
Database (PostgreSQL)

## Pembagian Tanggung Jawab:

- **Flutter**:
  - Camera capture
  - Liveness detection
  - GPS capture

- **Node.js**:
  - API utama
  - Validasi (GPS, IP, threshold)
  - Orchestrator ke ML service
  - Penyimpanan data

- **Python (InsightFace + FastAPI)**:
  - Face embedding
  - Face comparison (similarity)

---

# 5. TEKNOLOGI YANG DIGUNAKAN

## Frontend
- Flutter
- Camera plugin
- Geolocator
- Google ML Kit (face detection & liveness indicator)

## Backend
- Node.js (Express.js)
- Multer (file upload)
- Axios (HTTP communication)

## ML Service
- Python
- InsightFace
- FastAPI

## Database
- PostgreSQL

---

# 6. ALUR SISTEM

## 6.1 Enrollment (Registrasi Wajah)

Ambil 3–5 foto wajah
→ Kirim ke Node.js
→ Node.js kirim ke Python
→ Generate embedding
→ Simpan ke database

---

## 6.2 Verification (Absensi)

Ambil foto real-time
→ Liveness detection (blink / turn / smile)
→ Face detection
→ Ambil GPS
→ Kirim ke Node.js
→ Node.js kirim ke Python (compare)
→ Terima similarity score
→ Validasi:
   - Threshold wajah
   - Radius GPS
   - IP check
→ Simpan hasil absensi

---

# 7. DESAIN DATABASE

## Tabel Users
- id
- name
- email

## Tabel Face_Embeddings
- id
- user_id
- embedding (JSON)
- created_at

## Tabel Attendance
- id
- user_id
- photo_url
- latitude
- longitude
- ip_address
- similarity_score
- status (valid / rejected / suspicious)
- created_at

---

# 8. LOGIKA VALIDASI

## 8.1 Face Recognition
- Menggunakan cosine similarity
- Threshold awal: 0.8
- Menggunakan multi-embedding per user

## 8.2 Liveness Detection
- Challenge-response:
  - berkedip
  - senyum
  - menoleh
- Multi-frame (3–5 frame)

## 8.3 GPS Validation
- Radius maksimal: 100 meter
- Validasi di client dan server

## 8.4 IP Address Validation
- Digunakan sebagai sanity check
- Menggunakan IP geolocation API

## 8.5 Multi-Factor Validation

Valid jika:
- Face match ≥ threshold
- Liveness valid
- GPS dalam radius
- IP tidak anomali

---

# 9. STRATEGI KEAMANAN

1. Camera only
2. Liveness detection
3. Face recognition
4. GPS validation
5. IP anomaly detection
6. Server-side validation

---

# 10. ANOMALY DETECTION

- Lonjakan lokasi → flag
- Perubahan IP drastis → suspicious
- Ketidaksesuaian GPS vs IP → flag

---

# 11. LIMITASI SISTEM

- Tidak ada liveness tingkat lanjut
- GPS bisa dimanipulasi
- IP tidak selalu akurat
- Bisa ditembus attacker advanced

---

# 12. RISIKO TEKNIS

- False Positive
- False Negative
- Variasi kondisi (cahaya, sudut, kamera)

---

# 13. STRATEGI MITIGASI

- Multi-embedding
- Threshold tuning
- Retry
- Multi-layer validation

---

# 14. STRATEGI IMPLEMENTASI

Phase 1: Camera + GPS + API  
Phase 2: Face recognition  
Phase 3: Liveness + IP  
Phase 4: Optimization  

---

# 15. KEPUTUSAN

Dipilih:
- Node.js
- Python + InsightFace
- Microservice

Tidak dipilih:
- TFLite
- dlib
- API berbayar

---

# 16. KESIMPULAN

Sistem ini:
- Realistis
- Cukup aman untuk production awal
- Bisa dikembangkan

Pendekatan:
Layered Security + Multi-Signal Validation

---

# 17. CATATAN

- Bukan bank-grade system
- Perlu testing real
- Bergantung pada kualitas data
