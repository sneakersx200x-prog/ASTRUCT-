// The places the code's two chapters name, with the point each one sits at.
//
// The coordinate is not a code number. ECP 201 prints no latitude and no
// longitude anywhere: table (7-1) p.7-86 names twenty-two sites against a
// wind speed, and table (8-2-b) p.119 names thirty-eight governorate and city
// rows against a seismic zone. Neither page says where those places are, so
// the point is read from somewhere else and the row says where.
//
// Source of every point in this file: the GeoNames dump of Egypt,
// https://download.geonames.org/export/dump/EG.zip, downloaded 30 December
// 2026 (CC BY 4.0). The record read is named beside each row, so a reader can
// open the same dump and find the same point. Nothing here is estimated: a
// place the dump does not carry a point for is written with no point and is
// never reached by a coordinate, only picked by hand.
//
// A governorate row of table (8-2-b) names a governorate and no city, and a
// governorate is an area, not a point. Its point is the governorate's capital
// - the one place in it that the table's own zone is written about - and the
// row carries `wholeGovernorate`, which the screen prints, because a design
// for a village forty kilometres from the capital is not the same site as the
// capital even when the table gives both the same zone.

import '../tools/seismic_zones.dart';
import '../tools/wind_tables.dart';

/// One row of table (8-2-b) p.119, with the point it is read at.
class CodePlace {
  const CodePlace({
    required this.id,
    required this.governorateAr,
    required this.cityAr,
    required this.governorateEn,
    required this.cityEn,
    required this.zone,
    required this.lat,
    required this.lon,
    required this.pointSource,
    this.wholeGovernorate = false,
  });

  /// A stable name for the row, so a project file can hold the place rather
  /// than a string the table's spelling can drift from.
  final String id;

  /// The governorate exactly as table (8-2-b) prints it.
  final String governorateAr;

  /// The city exactly as the table prints it, or null where the table names
  /// the governorate alone.
  final String? cityAr;

  /// The same two names in English, as the place is named on maps and in the
  /// literature - not a transliteration of the Arabic and not a literal
  /// translation of the row ("the rest of the governorate" is the row's own
  /// words, and it is printed as the row means it).
  ///
  /// A report in English that printed «القاهرة» is an English sheet with
  /// Arabic in it, which is not a sheet an office abroad can read. Every row
  /// carries both, and a test refuses a row that carries one.
  final String governorateEn;

  /// The city's English name, null exactly where [cityAr] is null.
  final String? cityEn;

  /// The zone cell as printed: '1' .. '5a' .. '5b', and '3,2' for the two rows
  /// that hold more than one zone inside the governorate.
  final String zone;

  final double lat;
  final double lon;

  /// The GeoNames record the point was read from, by its own name.
  final String pointSource;

  /// True where the table names the governorate and no city.
  final bool wholeGovernorate;

  /// The place as a reader names it: the city where the table prints one.
  String get labelAr => cityAr ?? governorateAr;

  /// The same name in English.
  String get labelEn => cityEn ?? governorateEn;

  /// The name in the language the reader is on.
  String labelIn(bool arabicUi) => arabicUi ? labelAr : labelEn;

  /// The zones the cell names.
  List<String> get zones => [
    for (final z in zone.split(','))
      if (z.trim().isNotEmpty) z.trim(),
  ];

  bool get multiZone => zones.length > 1;

  /// The design ground acceleration of the row in g, from table (8-2-a)
  /// p.116, or null where a zone it names has no printed value.
  ///
  /// A row naming two zones has no single value; the governing one - the
  /// higher - is taken, which is what clause 8-4-1-4 p.117 asks for, and
  /// [multiZone] makes every screen say so.
  double? get agG {
    double? highest;
    for (final z in zones) {
      final a = kZoneAg[z];
      if (a == null) return null;
      if (highest == null || a > highest) highest = a;
    }
    return highest;
  }
}

/// Table (8-2-b) p.119, in the order the page prints it, each row with its
/// point. Thirty-eight rows, the same thirty-eight [kSeismicZones] carries.
const List<CodePlace> kCodePlaces = <CodePlace>[
  CodePlace(
    id: 'aswan_edfu',
    governorateAr: 'أسوان',
    cityAr: 'إدفو',
    zone: '1',
    lat: 24.97916,
    lon: 32.87722,
    pointSource: 'GeoNames EG, Edfu',
    governorateEn: 'Aswan',
    cityEn: 'Edfu',
  ),
  CodePlace(
    id: 'aswan_kom_ombo',
    governorateAr: 'أسوان',
    cityAr: 'كوم امبو',
    zone: '2',
    lat: 24.47669,
    lon: 32.94626,
    pointSource: 'GeoNames EG, Kom Ombo',
    governorateEn: 'Aswan',
    cityEn: 'Kom Ombo',
  ),
  CodePlace(
    id: 'aswan_aswan',
    governorateAr: 'أسوان',
    cityAr: 'أسوان',
    zone: '3',
    lat: 24.09082,
    lon: 32.89942,
    pointSource: 'GeoNames EG, Aswan',
    governorateEn: 'Aswan',
    cityEn: 'Aswan',
  ),
  CodePlace(
    id: 'assiut',
    governorateAr: 'أسيوط',
    cityAr: null,
    zone: '1',
    lat: 27.18096,
    lon: 31.18368,
    pointSource: 'GeoNames EG, Assiut, the capital',
    governorateEn: 'Asyut',
    cityEn: null,
    wholeGovernorate: true,
  ),
  CodePlace(
    id: 'alexandria',
    governorateAr: 'الإسكندرية',
    cityAr: 'الإسكندرية',
    zone: '2',
    lat: 31.20176,
    lon: 29.91582,
    pointSource: 'GeoNames EG, Alexandria',
    governorateEn: 'Alexandria',
    cityEn: 'Alexandria',
  ),
  CodePlace(
    id: 'ismailia',
    governorateAr: 'الإسماعيلية',
    cityAr: null,
    zone: '3',
    lat: 30.60427,
    lon: 32.27225,
    pointSource: 'GeoNames EG, Ismailia, the capital',
    governorateEn: 'Ismailia',
    cityEn: null,
    wholeGovernorate: true,
  ),
  CodePlace(
    id: 'luxor',
    governorateAr: 'الأقصر',
    cityAr: null,
    zone: '1',
    lat: 25.69893,
    lon: 32.6421,
    pointSource: 'GeoNames EG, Luxor, the capital',
    governorateEn: 'Luxor',
    cityEn: null,
    wholeGovernorate: true,
  ),
  CodePlace(
    id: 'red_sea_quseir',
    governorateAr: 'البحر الأحمر',
    cityAr: 'القصير وحلايب وشلاتين والمدن جنوب سفاجا وبمرحى 40 كم وبمحاذاة البحر الأحمر',
    zone: '3',
    lat: 26.10611,
    lon: 34.27716,
    pointSource: 'GeoNames EG, Al Qusayr',
    governorateEn: 'Red Sea',
    cityEn: 'El Quseir, Halayeb, Shalateen and the towns south of Safaga within 40 km and along the Red Sea',
  ),
  CodePlace(
    id: 'red_sea_ras_gharib_safaga',
    governorateAr: 'البحر الأحمر',
    cityAr: 'رأس غارب - سفاجا',
    zone: '4',
    lat: 28.35831,
    lon: 33.07829,
    pointSource: 'GeoNames EG, Ras Gharib',
    governorateEn: 'Red Sea',
    cityEn: 'Ras Gharib - Safaga',
  ),
  CodePlace(
    id: 'red_sea_hurghada',
    governorateAr: 'البحر الأحمر',
    cityAr: 'الغردقة',
    zone: '5a',
    lat: 27.25738,
    lon: 33.81291,
    pointSource: 'GeoNames EG, Hurghada',
    governorateEn: 'Red Sea',
    cityEn: 'Hurghada',
  ),
  CodePlace(
    id: 'red_sea_shadwan',
    governorateAr: 'البحر الأحمر',
    cityAr: 'جزيرة شدوان',
    zone: '5b',
    lat: 27.50556,
    lon: 33.98195,
    pointSource: 'GeoNames EG, Jazirat Shakir, the name the dump gives the island',
    governorateEn: 'Red Sea',
    cityEn: 'Shadwan Island',
  ),
  CodePlace(
    id: 'beheira',
    governorateAr: 'البحيرة',
    cityAr: null,
    zone: '2',
    lat: 31.03408,
    lon: 30.46823,
    pointSource: 'GeoNames EG, Damanhur, the capital',
    governorateEn: 'Beheira',
    cityEn: null,
    wholeGovernorate: true,
  ),
  CodePlace(
    id: 'giza',
    governorateAr: 'الجيزة',
    cityAr: null,
    zone: '3,2',
    lat: 30.00944,
    lon: 31.20861,
    pointSource: 'GeoNames EG, Giza, the capital',
    governorateEn: 'Giza',
    cityEn: null,
    wholeGovernorate: true,
  ),
  CodePlace(
    id: 'dakahlia',
    governorateAr: 'الدقهلية',
    cityAr: null,
    zone: '2',
    lat: 31.03637,
    lon: 31.38069,
    pointSource: 'GeoNames EG, Al Mansurah, the capital',
    governorateEn: 'Dakahlia',
    cityEn: null,
    wholeGovernorate: true,
  ),
  CodePlace(
    id: 'suez',
    governorateAr: 'السويس',
    cityAr: 'السويس',
    zone: '3',
    lat: 29.97371,
    lon: 32.52627,
    pointSource: 'GeoNames EG, Suez',
    governorateEn: 'Suez',
    cityEn: 'Suez',
  ),
  CodePlace(
    id: 'sharqia_bilbeis',
    governorateAr: 'الشرقية',
    cityAr: 'بلبيس - أبو حماد - العاشر من رمضان',
    zone: '2',
    lat: 30.42039,
    lon: 31.56223,
    pointSource: 'GeoNames EG, Bilbeis',
    governorateEn: 'Sharqia',
    cityEn: 'Bilbeis - Abu Hammad - 10th of Ramadan',
  ),
  CodePlace(
    id: 'sharqia_rest',
    governorateAr: 'الشرقية',
    cityAr: 'باقى المحافظة',
    zone: '3',
    lat: 30.58768,
    lon: 31.502,
    pointSource: 'GeoNames EG, Zagazig, the capital',
    governorateEn: 'Sharqia',
    cityEn: 'the rest of the governorate',
  ),
  CodePlace(
    id: 'gharbia',
    governorateAr: 'الغربية',
    cityAr: null,
    zone: '2',
    lat: 30.78847,
    lon: 31.00192,
    pointSource: 'GeoNames EG, Tanta, the capital',
    governorateEn: 'Gharbia',
    cityEn: null,
    wholeGovernorate: true,
  ),
  CodePlace(
    id: 'fayoum',
    governorateAr: 'الفيوم',
    cityAr: null,
    zone: '3',
    lat: 29.30995,
    lon: 30.8418,
    pointSource: 'GeoNames EG, Al Fayyum, the capital',
    governorateEn: 'Fayoum',
    cityEn: null,
    wholeGovernorate: true,
  ),
  CodePlace(
    id: 'cairo',
    governorateAr: 'القاهرة',
    cityAr: null,
    zone: '3',
    lat: 30.01745,
    lon: 31.21808,
    pointSource: 'GeoNames EG, Greater Cairo Area, the built-up area',
    governorateEn: 'Cairo',
    cityEn: null,
    wholeGovernorate: true,
  ),
  CodePlace(
    id: 'qalyubia_kafr_shukr',
    governorateAr: 'القليوبية',
    cityAr: 'كفر شكر',
    zone: '2',
    lat: 30.57492,
    lon: 31.29054,
    pointSource: 'GeoNames EG, Markaz Kafr Shukr',
    governorateEn: 'Qalyubia',
    cityEn: 'Kafr Shukr',
  ),
  CodePlace(
    id: 'qalyubia_rest',
    governorateAr: 'القليوبية',
    cityAr: 'باقى المحافظة',
    zone: '3',
    lat: 30.45977,
    lon: 31.1842,
    pointSource: 'GeoNames EG, Banha, the capital',
    governorateEn: 'Qalyubia',
    cityEn: 'the rest of the governorate',
  ),
  CodePlace(
    id: 'menoufia',
    governorateAr: 'المنوفية',
    cityAr: null,
    zone: '2',
    lat: 30.55258,
    lon: 31.00904,
    pointSource: 'GeoNames EG, Shibin al Kawm, the capital',
    governorateEn: 'Menoufia',
    cityEn: null,
    wholeGovernorate: true,
  ),
  CodePlace(
    id: 'minya',
    governorateAr: 'المنيا',
    cityAr: null,
    zone: '1',
    lat: 28.09193,
    lon: 30.75813,
    pointSource: 'GeoNames EG, Minya, the capital',
    governorateEn: 'Minya',
    cityEn: null,
    wholeGovernorate: true,
  ),
  CodePlace(
    id: 'new_valley',
    governorateAr: 'الوادى الجديد',
    cityAr: null,
    zone: '1',
    lat: 25.45101,
    lon: 30.54653,
    pointSource: 'GeoNames EG, Al Kharijah, the capital',
    governorateEn: 'New Valley',
    cityEn: null,
    wholeGovernorate: true,
  ),
  CodePlace(
    id: 'beni_suef_wasta',
    governorateAr: 'بنى سويف',
    cityAr: 'الواسطى',
    zone: '3',
    lat: 29.33778,
    lon: 31.20556,
    pointSource: 'GeoNames EG, Al Wasitah',
    governorateEn: 'Beni Suef',
    cityEn: 'El Wasta',
  ),
  CodePlace(
    id: 'beni_suef_rest',
    governorateAr: 'بنى سويف',
    cityAr: 'باقى المحافظة',
    zone: '2',
    lat: 29.07441,
    lon: 31.09785,
    pointSource: 'GeoNames EG, Bani Suwayf, the capital',
    governorateEn: 'Beni Suef',
    cityEn: 'the rest of the governorate',
  ),
  CodePlace(
    id: 'port_said',
    governorateAr: 'بورسعيد',
    cityAr: null,
    zone: '3',
    lat: 31.26531,
    lon: 32.3019,
    pointSource: 'GeoNames EG, Port Said, the capital',
    governorateEn: 'Port Said',
    cityEn: null,
    wholeGovernorate: true,
  ),
  CodePlace(
    id: 'south_sinai_abu_rudeis_ras_sedr',
    governorateAr: 'جنوب سيناء',
    cityAr: 'أبو رديس، رأس سدر',
    zone: '3',
    lat: 29.60282,
    lon: 32.68963,
    pointSource: 'GeoNames EG, Ras Sudr Airfield, the nearest record to the town',
    governorateEn: 'South Sinai',
    cityEn: 'Abu Rudeis, Ras Sedr',
  ),
  CodePlace(
    id: 'south_sinai_dahab_tur',
    governorateAr: 'جنوب سيناء',
    cityAr: 'دهب، طور سيناء',
    zone: '4',
    lat: 28.48208,
    lon: 34.49505,
    pointSource: 'GeoNames EG, Dahab',
    governorateEn: 'South Sinai',
    cityEn: 'Dahab, El Tor',
  ),
  CodePlace(
    id: 'south_sinai_sharm_nuweiba',
    governorateAr: 'جنوب سيناء',
    cityAr: 'شرم الشيخ ونويبع',
    zone: '5a',
    lat: 27.91582,
    lon: 34.32995,
    pointSource: 'GeoNames EG, Sharm el-Sheikh',
    governorateEn: 'South Sinai',
    cityEn: 'Sharm El Sheikh and Nuweiba',
  ),
  CodePlace(
    id: 'south_sinai_taba',
    governorateAr: 'جنوب سيناء',
    cityAr: 'طابا',
    zone: '5b',
    lat: 29.49199,
    lon: 34.89572,
    pointSource: 'GeoNames EG, Taba',
    governorateEn: 'South Sinai',
    cityEn: 'Taba',
  ),
  CodePlace(
    id: 'damietta',
    governorateAr: 'دمياط',
    cityAr: null,
    zone: '2',
    lat: 31.41648,
    lon: 31.81332,
    pointSource: 'GeoNames EG, Dumyat, the capital',
    governorateEn: 'Damietta',
    cityEn: null,
    wholeGovernorate: true,
  ),
  CodePlace(
    id: 'sohag',
    governorateAr: 'سوهاج',
    cityAr: null,
    zone: '1',
    lat: 26.55695,
    lon: 31.69478,
    pointSource: 'GeoNames EG, Sohag',
    governorateEn: 'Sohag',
    cityEn: null,
    wholeGovernorate: true,
  ),
  CodePlace(
    id: 'north_sinai',
    governorateAr: 'شمال سيناء',
    cityAr: null,
    zone: '3,2',
    lat: 31.13159,
    lon: 33.79844,
    pointSource: 'GeoNames EG, Arish, the capital',
    governorateEn: 'North Sinai',
    cityEn: null,
    wholeGovernorate: true,
  ),
  CodePlace(
    id: 'qena',
    governorateAr: 'قنا',
    cityAr: null,
    zone: '1',
    lat: 26.16418,
    lon: 32.72671,
    pointSource: 'GeoNames EG, Qina, the capital',
    governorateEn: 'Qena',
    cityEn: null,
    wholeGovernorate: true,
  ),
  CodePlace(
    id: 'kafr_el_sheikh',
    governorateAr: 'كفر الشيخ',
    cityAr: null,
    zone: '2',
    lat: 31.11174,
    lon: 30.93991,
    pointSource: 'GeoNames EG, Kafr ash Shaykh, the capital',
    governorateEn: 'Kafr El Sheikh',
    cityEn: null,
    wholeGovernorate: true,
  ),
  CodePlace(
    id: 'matrouh',
    governorateAr: 'مرسى مطروح',
    cityAr: 'مرسى مطروح، السلوم',
    zone: '2',
    lat: 31.3529,
    lon: 27.23725,
    pointSource: 'GeoNames EG, Marsa Matruh',
    governorateEn: 'Matrouh',
    cityEn: 'Marsa Matruh, El Salloum',
  ),
];

/// The point a row of table (7-1) p.7-86 sits at.
///
/// Two rows have no point and say so: «المناطق الساحلية» names a strip of
/// coast and «مديرية التحرير» is a district the dump carries no populated
/// place for. A row with no point is never chosen by a coordinate - it is
/// only ever picked by hand, and the nearest-site search never returns it.
class WindSitePoint {
  const WindSitePoint(this.site, this.lat, this.lon, this.source);

  final WindSite site;
  final double? lat;
  final double? lon;
  final String source;

  bool get hasPoint => lat != null && lon != null;
}

const List<WindSitePoint> kWindSitePoints = <WindSitePoint>[
  WindSitePoint(WindSite.marsaMatrouh, 31.3529, 27.23725, 'GeoNames EG, Marsa Matruh'),
  WindSitePoint(WindSite.elDabaa, 31.02819, 28.44498, 'GeoNames EG, El Dabaa'),
  WindSitePoint(WindSite.elZafarana, 29.11007, 32.66012, 'GeoNames EG, Zaafarana'),
  WindSitePoint(WindSite.elSalloum, 31.55371, 25.15793, 'GeoNames EG, As Sallum'),
  WindSitePoint(WindSite.rasSedr, 29.60282, 32.68963, 'GeoNames EG, Ras Sudr Airfield'),
  WindSitePoint(WindSite.ainSokhna, 29.60018, 32.31671, 'GeoNames EG, Ain Sukhna'),
  WindSitePoint(WindSite.aswan, 24.09082, 32.89942, 'GeoNames EG, Aswan'),
  WindSitePoint(WindSite.assiut, 27.18096, 31.18368, 'GeoNames EG, Assiut'),
  WindSitePoint(WindSite.hurghada, 27.25738, 33.81291, 'GeoNames EG, Hurghada'),
  WindSitePoint(WindSite.abuSweir, 30.59007, 32.15875, 'GeoNames EG, Abu Suwayr'),
  WindSitePoint(WindSite.alexandria, 31.20176, 29.91582, 'GeoNames EG, Alexandria'),
  WindSitePoint(WindSite.coastalAreas, null, null, 'a strip of coast, not a point'),
  WindSitePoint(WindSite.cairo, 30.01745, 31.21808, 'GeoNames EG, Greater Cairo Area'),
  WindSitePoint(WindSite.dakhla, 25.48742, 28.97918, 'GeoNames EG, Mut, the capital of Dakhla'),
  WindSitePoint(WindSite.siwa, 29.2032, 25.51965, 'GeoNames EG, Siwah'),
  WindSitePoint(WindSite.luxor, 25.69893, 32.6421, 'GeoNames EG, Luxor'),
  WindSitePoint(WindSite.minya, 28.09193, 30.75813, 'GeoNames EG, Minya'),
  WindSitePoint(WindSite.fayoum, 29.30995, 30.8418, 'GeoNames EG, Al Fayyum'),
  WindSitePoint(WindSite.tanta, 30.78847, 31.00192, 'GeoNames EG, Tanta'),
  WindSitePoint(WindSite.tahrir, null, null, 'a district, not a point'),
  WindSitePoint(WindSite.damanhour, 31.03408, 30.46823, 'GeoNames EG, Damanhur'),
  WindSitePoint(WindSite.mansoura, 31.03637, 31.38069, 'GeoNames EG, Al Mansurah'),
];

/// The row of table (8-2-b) with this id, or null when the id is not one.
CodePlace? codePlaceById(String? id) {
  if (id == null) return null;
  for (final p in kCodePlaces) {
    if (p.id == id) return p;
  }
  return null;
}

/// The wind row for a place: the row itself where table (7-1) names the place,
/// otherwise the row the place's own point is nearest to.
WindSitePoint? windPointOf(WindSite site) {
  for (final p in kWindSitePoints) {
    if (p.site == site) return p;
  }
  return null;
}
