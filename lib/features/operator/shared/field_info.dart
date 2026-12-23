/// Teks penjelasan field yang tampil lewat tombol info (i).
class FieldInfo {
  FieldInfo._();

  static const taggingProject =
      'Penanda kegiatan apakah kegiatan tersebut termasuk Proyek Strategis Nasional (PSN), '
      'Instruksi Presiden (Inpres), Ibu Kota Nusantara (IKN), Major Project; '
      'apabila tidak ada/tidak tahu bisa diisi "dan lain lain".';

  static const nomorPerpres =
      'Nomor Perpres yang dijadikan dasar pelaksanaan pekerjaan; '
      'nomor perpres yang digunakan untuk kontrak; '
      'apabila tidak ada/tidak tahu bisa diisi "-".';

  static const namaSumur =
      'Contoh: SUMUR [spasi] NAMA DESA [spasi] NO URUT '
      '(ketika di desa itu lebih dari 1 sumur).';

  static const kodeIntegrasiMonev =
      'Di web SIATAB, memilih data Monev sumber akan mengisi otomatis field terkait '
      '(balai, koordinat, elevasi, dst). Di aplikasi mobile, isi manual. '
      'Boleh dikosongkan.';

  static const latitude = 'Contoh penulisan decimal degree, mis. -6.200000';

  static const keteranganOperasi =
      'Jelaskan keterangan/status pengoperasian infrastruktur. Wajib diisi; '
      'tulis "-" bila tidak ada keterangan tambahan.';
}
