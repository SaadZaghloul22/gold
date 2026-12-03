import '../l10n/strings.dart';

/// Countries offered (same set as the maelumatii site), Gulf first.
class Country {
  const Country(this.code, this.name, this.flag, this.currency, this.unit, this.decimals, {this.tola = false, required this.en});

  /// ISO 3166 code, used as the saved choice.
  final String code;
  final String name;

  /// English name.
  final String en;
  final String flag;

  /// ISO 4217 currency code.
  final String currency;

  /// Arabic currency name shown next to prices.
  final String unit;
  final int decimals;

  /// Markets where gold is also quoted per tola (11.6638 g).
  final bool tola;

  /// Name in the app language.
  String get label => Lang.ar ? name : en;

  /// Currency shown next to prices: Arabic name, or the ISO code in English.
  String get unitText => Lang.ar ? unit : currency;
}

const countries = <Country>[
  Country('AE', 'الإمارات', '🇦🇪', 'AED', 'درهم', 2, tola: true, en: 'UAE'),
  Country('SA', 'السعودية', '🇸🇦', 'SAR', 'ريال', 2, en: 'Saudi Arabia'),
  Country('KW', 'الكويت', '🇰🇼', 'KWD', 'دينار', 3, en: 'Kuwait'),
  Country('QA', 'قطر', '🇶🇦', 'QAR', 'ريال', 2, en: 'Qatar'),
  Country('OM', 'عُمان', '🇴🇲', 'OMR', 'ريال', 3, en: 'Oman'),
  Country('BH', 'البحرين', '🇧🇭', 'BHD', 'دينار', 3, en: 'Bahrain'),
  Country('EG', 'مصر', '🇪🇬', 'EGP', 'جنيه', 0, en: 'Egypt'),
  Country('JO', 'الأردن', '🇯🇴', 'JOD', 'دينار', 3, en: 'Jordan'),
  Country('IQ', 'العراق', '🇮🇶', 'IQD', 'دينار', 0, en: 'Iraq'),
  Country('LB', 'لبنان', '🇱🇧', 'LBP', 'ليرة', 0, en: 'Lebanon'),
  Country('YE', 'اليمن', '🇾🇪', 'YER', 'ريال', 0, en: 'Yemen'),
  Country('MA', 'المغرب', '🇲🇦', 'MAD', 'درهم', 2, en: 'Morocco'),
  Country('DZ', 'الجزائر', '🇩🇿', 'DZD', 'دينار', 0, en: 'Algeria'),
  Country('TN', 'تونس', '🇹🇳', 'TND', 'دينار', 2, en: 'Tunisia'),
  Country('LY', 'ليبيا', '🇱🇾', 'LYD', 'دينار', 2, en: 'Libya'),
  Country('TR', 'تركيا', '🇹🇷', 'TRY', 'ليرة', 0, en: 'Turkey'),
  Country('IN', 'الهند', '🇮🇳', 'INR', 'روبية', 0, tola: true, en: 'India'),
  Country('PK', 'باكستان', '🇵🇰', 'PKR', 'روبية', 0, tola: true, en: 'Pakistan'),
  Country('BD', 'بنغلاديش', '🇧🇩', 'BDT', 'تاكا', 0, tola: true, en: 'Bangladesh'),
  Country('NP', 'نيبال', '🇳🇵', 'NPR', 'روبية', 0, tola: true, en: 'Nepal'),
  Country('LK', 'سريلانكا', '🇱🇰', 'LKR', 'روبية', 0, en: 'Sri Lanka'),
  Country('PH', 'الفلبين', '🇵🇭', 'PHP', 'بيسو', 0, en: 'Philippines'),
  Country('MY', 'ماليزيا', '🇲🇾', 'MYR', 'رينغيت', 2, en: 'Malaysia'),
  Country('ID', 'إندونيسيا', '🇮🇩', 'IDR', 'روبية', 0, en: 'Indonesia'),
  Country('SG', 'سنغافورة', '🇸🇬', 'SGD', 'دولار', 2, en: 'Singapore'),
  Country('TH', 'تايلاند', '🇹🇭', 'THB', 'باهت', 2, en: 'Thailand'),
  Country('VN', 'فيتنام', '🇻🇳', 'VND', 'دونغ', 0, en: 'Vietnam'),
  Country('CN', 'الصين', '🇨🇳', 'CNY', 'يوان', 2, en: 'China'),
  Country('JP', 'اليابان', '🇯🇵', 'JPY', 'ين', 0, en: 'Japan'),
  Country('US', 'أمريكا', '🇺🇸', 'USD', 'دولار', 2, en: 'United States'),
  Country('CA', 'كندا', '🇨🇦', 'CAD', 'دولار', 2, en: 'Canada'),
  Country('MX', 'المكسيك', '🇲🇽', 'MXN', 'بيسو', 2, en: 'Mexico'),
  Country('BR', 'البرازيل', '🇧🇷', 'BRL', 'ريال', 2, en: 'Brazil'),
  Country('GB', 'بريطانيا', '🇬🇧', 'GBP', 'إسترليني', 2, en: 'United Kingdom'),
  Country('DE', 'ألمانيا (اليورو)', '🇪🇺', 'EUR', 'يورو', 2, en: 'Eurozone (Euro)'),
  Country('CH', 'سويسرا', '🇨🇭', 'CHF', 'فرنك', 2, en: 'Switzerland'),
  Country('AU', 'أستراليا', '🇦🇺', 'AUD', 'دولار', 2, en: 'Australia'),
  Country('ZA', 'جنوب أفريقيا', '🇿🇦', 'ZAR', 'راند', 2, en: 'South Africa'),
  Country('NG', 'نيجيريا', '🇳🇬', 'NGN', 'نايرا', 0, en: 'Nigeria'),
  Country('GH', 'غانا', '🇬🇭', 'GHS', 'سيدي', 2, en: 'Ghana'),
  Country('KE', 'كينيا', '🇰🇪', 'KES', 'شلن', 0, en: 'Kenya'),
];

Country countryByCode(String? code) =>
    countries.firstWhere((c) => c.code == code, orElse: () => countries.first);

/// Currencies pegged to the US dollar at an official fixed rate (same as the site).
const pegs = <String, double>{
  'USD': 1,
  'AED': 3.6725,
  'SAR': 3.75,
  'QAR': 3.64,
  'OMR': 0.3845,
  'BHD': 0.376,
  'JOD': 0.709,
};
