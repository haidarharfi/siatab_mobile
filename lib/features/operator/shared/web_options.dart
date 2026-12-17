/// Pilihan dropdown yang disamakan persis dengan form website SIATAB
/// (storage/formSetting/{Sumur,MataAir,Sungai,PenampunganAirHujan}Form.json).
/// Nilai inilah yang tersimpan di database, jadi jangan diubah tanpa
/// menyamakan dengan website.
class WebOptions {
  WebOptions._();

  // ---- Dipakai bersama (sama di semua form) ----
  static const statusOperasi = ['Operasi', 'Tidak Operasi', 'Tidak Aktif'];
  static const tagging = [
    'PSN',
    'Inpres',
    'Major Project',
    'IKN',
    'Dan Lain-lain',
  ];
  static const lintasKewenangan = [
    'Dalam Kab/Kot',
    'Lintas Kab/Kot',
    'Lintas Provinsi',
    'Strategis Nasional',
    'Lintas Negara',
  ];
  static const sumberDana = ['APBN', 'Loan', 'SBSN', 'Lain-Lain'];
  static const serahTerima = ['Sudah', 'Belum', 'Dihibahkan'];
  static const kondisi = ['Baik', 'Rusak Ringan', 'Rusak Berat'];
  static const kondisiAtauTidakAda = [
    'Baik',
    'Rusak Ringan',
    'Rusak Berat',
    'Tidak Ada',
  ];
  static const jenisSistem = [
    'Sistem Penyediaan Air Baku (SPAB)',
    'Sistem Penyediaan Air Minum (SPAM)',
    'Sistem Air Baku (SAB)',
    'Jaringan Air Baku (JAB)',
    'Air Baku (AB)',
    'dan lain-lain',
  ];

  // ---- Intake Sungai & PAH ----
  static const statusPekerjaanSungai = [
    'Selesai',
    'Perlu Studi',
    'Sudah Studi',
    'Berjalan',
  ];
  static const kewenanganUmum = [
    'Pusat',
    'Provinsi',
    'Kabupaten/Kota',
    'BUMN',
    'Swasta',
  ];
  static const opOlehUmum = [
    'Pusat',
    'Provinsi',
    'Kabupaten/Kota',
    'Masyarakat',
    'BUMN',
    'Swasta',
    'Kelompok Masyarakat',
  ];

  // ---- Sumur ----
  static const statusPekerjaanSumur = [
    'Sudah Terbangun',
    'Sedang Terbangun',
    'Tahap Rencana',
  ];
  static const kewenanganSumur = [
    'Pusat',
    'Provinsi',
    'Kabupaten/Kota',
    'Swasta',
    'BUMN',
  ];
  static const opOlehSumur = [
    'Pusat',
    'Provinsi',
    'Kabupaten/Kota',
    'Swasta',
    'BUMN',
    'Kelompok Masyarakat',
  ];

  // ---- Mata Air ----
  static const statusPekerjaanMataAir = ['Operasi', 'Rencana', 'Berjalan'];

  // ---- PAH ----
  static const kelompokDataPah = ['ABSAH', 'PAH'];
  static const sistemPengambilanPah = [
    'Pompa Dragon',
    'Manual Timba',
    'Perpipaan',
  ];
}
