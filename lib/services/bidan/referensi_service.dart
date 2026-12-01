import '../../models/obat_model.dart';
import '../api_client.dart';

/// Data referensi untuk dropdown peran Bidan (read-only).
///
///   final service = BidanReferensiService();
///   final daftar = await service.obat();   // List<ObatModel>
///
/// Error yang dilempar selalu [ApiException] (ditangani ApiClient).
class BidanReferensiService {
  final ApiClient _api = ApiClient();

  /// GET /bidan/referensi/obat
  Future<List<ObatModel>> obat() async {
    final dynamic json = await _api.get('/bidan/referensi/obat');
    final dynamic isi = ApiClient.ambilData(json);

    final List<ObatModel> hasil = [];
    if (isi is List) {
      for (final item in isi) {
        hasil.add(ObatModel.fromJson(Map<String, dynamic>.from(item as Map)));
      }
    }
    return hasil;
  }
}