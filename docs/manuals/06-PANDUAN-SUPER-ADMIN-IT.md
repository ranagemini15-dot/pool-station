# Panduan Pemakaian — Super Admin / IT (`SUPER_ADMIN`)

**Platform Utama:** Web Command Center — Grup **`Sistem & Integrasi`** (`/settings/*`, `/audit`)  
**Kembali ke:** [Indeks & Glosarium](00-INDEX-DAN-GLOSARIUM.md)

---

## 1. Manajemen Pengguna, RBAC 3.5D & Kiosk (`/settings/users` & `/settings/rbac`)

Halaman **`/settings/users`** memiliki 4 tab administrasi utama:

### A. Tab `Users & Scopes`
- Buat atau kelola penugasan **Role + Data Scope (Record Set)**:
  - `ALL_TENANT`: Seluruh data tenant.
  - `POOL`: Terbatas pada satu lokasi *pool*.
  - `DEPARTMENT`: Terbatas pada satu divisi/departemen.
  - `OWNERSHIP`: Terbatas pada unit `OWNED` atau `RENTED`.
- Mendukung **Multi-Role**, **Extra Allow** (izin tambahan), **Explicit Deny** (pengecualian izin), dan batas waktu aktif scope (`valid_from` / `valid_until`).
- Gunakan tombol **Reset Password** untuk mengatur ulang kata sandi akun karyawan.

### B. Tab `Custom Roles` (dan Halaman `/settings/rbac`)
- `/settings/rbac` menampilkan **Matriks RBAC langsung dari database** (`sys_roles` × `sys_permissions` kanonik) serta tab referensi UI.
- Anda dapat membuat *Custom Role* baru, menyesuaikan kombinasi izin, dan mengaktifkan/menonaktifkan role tanpa mengubah kode aplikasi.

### C. Tab `Approval Delegations (Plt)`
- Kelola pelimpahan sementara wewenang approval antar pejabat berbatas waktu (sistem menolak delegasi ke diri sendiri).
- Cabut (*Revoke*) delegasi lebih awal jika pejabat asli kembali bertugas — **wajib mengisi alasan**.

### D. Tab `Active Sessions & Kiosk Tokens`
- Pantau seluruh sesi login aktif (`WEB`, `MOBILE`, `API_TOKEN`, `KIOSK_DEVICE`) dan lakukan *Force Logout / Revoke* bila perangkat hilang atau karyawan *resign*.
- **Penerbitan Kiosk Device Token:**
  1. Pilih lokasi **Pool** tujuan dan beri nama perangkat (contoh: `Monitor Pos Gerbang HQ`).
  2. Setelah diterbitkan, **salin token plaintext segera** karena hanya ditampilkan **1 kali** di layar.
  3. Token Kiosk bersifat *read-only* khusus `/board?kiosk=true` dan terpisah dari akun login admin.

---

## 2. Integration Hub (`/settings/integrations`)

Seluruh konektor eksternal (**HRIS Bridge**, **ERP SYSPRO**, **WhatsApp Evolution / Gateway**, **GPS Tracker**) dikelola lewat UI tanpa mengubah `.env` secara manual:

1. **Tambah / Edit Konektor:** Isi `base_url`, tipe autentikasi, dan kredensial (otomatis dienkripsi **AES-256-GCM** dan selalu tampil **`[REDACTED]`** pada log & respons API).
2. **Test Connection:** Pastikan konektivitas API eksternal merespons normal sebelum mengaktifkan sinkronisasi.
3. **Field Mapping JSON & Dry-Run Preview:** Sesuaikan pemetaan *JSON path* dan uji hasil transformasi tanpa menulis ke database operasional.
4. **Manual Sync HRIS:** Jalankan sinkronisasi karyawan, hierarki approval, supir, dan jadwal kehadiran (atur rentang tanggal sesuai kebutuhan). Periksa ringkasan jumlah record sukses/dilewati/gagal.

> **Batas Integrasi ERP (SYSPRO):** Pool Station hanya mengirim perintah *Business Object* operasional via `sys_erp_outbox` (`PR_CREATE`, `ASSET_TRANSFER`, `ASSET_RETURN`, `ASSET_RETIRE`). Siklus `PR -> PO -> Receipt -> AP` dan GL tetap dijalankan di ERP SYSPRO.

---

## 3. Webhooks & Delivery Logs (`/settings/webhooks`)

- Kelola **Outbound Webhooks** (mengirim event ke n8n/WA/ERP) dan **Inbound Webhooks** (menerima event dari sistem eksternal).
- **HMAC Secret:** Secret hanya ditampilkan 1 kali saat pembuatan. Gunakan fitur **Rotate Secret** (mendukung *grace window* 24 jam) saat melakukan rotasi berkala.
- Gunakan **Send Test Event** untuk menguji endpoint penerima.
- Pada **Delivery Logs**, pantau status (`DELIVERED`, `RETRYING`, `FAILED`, `DEAD_LETTER`) dan gunakan tombol **Replay** setelah memperbaiki gangguan pada server tujuan.

---

## 4. Custom Field Builder (`/settings/custom-fields`)

Tambahkan atribut khusus tenant tanpa mengubah struktur tabel database inti:
- Pilih entitas target (Kendaraan, Karyawan, Booking, Work Order, Vendor, Insiden, dll.).
- Tentukan tipe field: `TEXT`, `NUMBER`, `DATE`, `BOOLEAN`, `SELECT`, atau `MULTI_SELECT`.
- Field aktif otomatis dirender oleh `DynamicFieldRenderer` pada form terkait.

---

## 5. Security & Audit Log (`/audit`)

Tabel `aud_audit_logs` bersifat **append-only / immutable** (dilindungi trigger database yang menolak `UPDATE` dan `DELETE`):
- **Filter:** Cari berdasarkan modul, jenis aksi, rentang tanggal, atau penanda sensitif (*override*, *swap*, *revoke*, perubahan kredensial).
- **`AuditDiffViewer`:** Klik baris log untuk membandingkan perubahan nilai **`before_data`** vs **`after_data`** serta alasan aksi.
- **Akses PII Teraudit (`PII_VIEWED`):** Membuka data asli KTP/SIM `EXTERNAL_DRIVER` wajib melalui mekanisme ini agar tercatat siapa, kapan, dan untuk tiket mana data diakses.
- **Export CSV:** Unduh laporan audit untuk kebutuhan pemeriksaan internal/eksternal (aksi ekspor sendiri ikut tercatat di Audit Log).

---

## 6. Checklist Operasional Keamanan IT

- Gunakan **Tenant UUID switcher** pada popover profil hanya saat Anda memang berwenang mengelola lebih dari satu entitas/tenant.
- Cabut sesi aktif dan Kiosk Device Token lama secara berkala.
- Periksa indikator awan status API (hijau) di kanan atas header dan pantau tab **ERP Outbox** di `/assets` untuk memastikan tidak ada antrean macet.
