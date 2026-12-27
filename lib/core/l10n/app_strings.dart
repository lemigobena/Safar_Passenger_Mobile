/// Supported app languages matching the Safar backend (`EN | AM | AO`).
enum AppLocale {
  en('EN', 'English', 'EN'),
  am('AM', 'Amharic', 'አማ'),
  ao('AO', 'Oromo', 'AO');

  final String code;
  final String englishName;
  final String shortNative;

  const AppLocale(this.code, this.englishName, this.shortNative);

  static AppLocale fromCode(String? code) {
    switch (code?.toUpperCase()) {
      case 'AM':
        return AppLocale.am;
      case 'AO':
      case 'OM':
        return AppLocale.ao;
      default:
        return AppLocale.en;
    }
  }
}

/// Centralized typed strings for `EN`, `AM`, and `AO`.
///
/// Zero codegen friction and instant reactive switching via [LocaleController].
class AppStrings {
  final AppLocale locale;

  const AppStrings(this.locale);

  String _pick(String en, String am, String ao) {
    switch (locale) {
      case AppLocale.en:
        return en;
      case AppLocale.am:
        return am;
      case AppLocale.ao:
        return ao;
    }
  }

  // Brand & Common
  String get brandName => _pick('SAFAR', 'ሳፋር', 'SAFAR');
  String get brandPassenger =>
      _pick('SAFAR', 'ሳፋር · ተሳፋሪ', 'SAFAR');
  String get retry => _pick('Retry', 'እንደገና ሞክር', 'Irra deebi\'i');
  String get cancel => _pick('Cancel', 'ሰርዝ', 'Haqi');
  String get close => _pick('Close', 'ዝጋ', 'Cufi');
  String get save => _pick('Save', 'አስቀምጥ', 'Olkaa\'i');
  String get back => _pick('Back', 'ተመለስ', 'Duubatti');
  String get loading => _pick('Loading...', 'በመጫን ላይ...', 'Fe\'aa jira...');
  String get currencyEtb => _pick('ETB', 'ብር', 'ETB');
  String get cachedLabel => _pick('Cached', 'ተቀምጧል', 'Kuufame');
  String get clearFilters =>
      _pick('Clear filters', 'ማጣሪያዎችን አጽዳ', 'Calaltuu haqi');

  String fareText(int amountEtb) => '$amountEtb $currencyEtb';

  // Bottom Navigation
  String get navSearch => _pick('Search', 'ፈልግ', 'Barbaadi');
  String get navTickets => _pick('Tickets', 'ቲኬቶች', 'Tikeetii');
  String get navProfile => _pick('Profile', 'መገለጫ', 'Eenyummaa');

  // USSD / Offline Banners
  String get offlineDialUssdCompact => _pick(
        'Offline? Dial *842#',
        'ኢንተርኔት ከሌለ *842# ይደውሉ',
        'Interneetii malee *842# bilbili',
      );
  String get ussdBadge => _pick('USSD', 'USSD', 'USSD');
  String get noInternetFooterPrefix =>
      _pick('No internet? Dial ', 'ኢንተርኔት የለም? ', 'Interneetiin hin jiru? ');
  String get noInternetFooterSuffix => _pick(
        ' to book by phone.',
        ' ደውለው በስልክ ይያዙ።',
        ' bilbilaan qabsiisi.',
      );
  String offlineSynced(String time) => _pick(
        'Offline · Synced $time',
        'ከመስመር ውጭ · $time ተቀምጧል',
        'Intarneetii malee · $time',
      );
  String get bookViaUssdTitle => _pick(
        'Book via USSD',
        'በ USSD ይያዙ',
        'USSD dhaan qabsiisi',
      );
  String get bookViaUssdSubtitle => _pick(
        'EN · አማ · AO on any GSM phone',
        'EN · አማ · AO በማንኛውም ስልክ',
        'EN · አማ · AO bilbila kam irrattuu',
      );
  String get dialUssdCta => _pick(
        'Dial *842#',
        '*842# ይደውሉ',
        '*842# Bilbili',
      );

  // Auth — 01 Login
  String get signInTitle => _pick('Sign in', 'ግባ', 'Seeni');
  String get welcomeBack =>
      _pick('Welcome back!', 'እንኳን በደህና ተመለሱ!', 'Baga nagaan deebitan!');
  String get phoneNumber => _pick('Phone number', 'ስልክ ቁጥር', 'Lakkoofsa bilbilaa');
  String get password => _pick('Password', 'የይለፍ ቃል', 'Jecha darbii');
  String get enterPasswordHint =>
      _pick('Enter your password', 'የይለፍ ቃልዎን ያስገቡ', 'Jecha darbii galchi');
  String get rememberMe => _pick('Remember me', 'አስታውሰኝ', 'Na yaadadhu');
  String get otpReset => _pick('OTP reset', 'በ OTP ቀይር', 'OTP dhaan jijjiiri');
  String get noAccount =>
      _pick("Don't have an account? ", 'መለያ የለዎትም? ', 'Herrega hin qabduu? ');
  String get signUpLink => _pick('Sign up', 'ተመዝገብ', 'Galmaa\'i');

  // Auth — 02 Register
  String get signUpTitle => _pick('Sign up', 'ተመዝገብ', 'Galmaa\'i');
  String get heyWelcome =>
      _pick('Hey, welcome!', 'እንኳን በደህና መጡ!', 'Baga nagaan dhuftan!');
  String get fullName => _pick('Full name', 'ሙሉ ስም', 'Maqaa guutuu');
  String get fullNameHint => _pick('Abebe Kebede', 'አበበ ከበደ', 'Abebe Kebede');
  String get appLanguage =>
      _pick('App language', 'የመተግበሪያ ቋንቋ', 'Afaan appii');
  String get passwordMinHint =>
      _pick('At least 8 characters', 'ቢያንስ 8 ቁምፊዎች', 'Yoo xiqqaate arfii 8');
  String get createAccount =>
      _pick('Create account', 'መለያ ፍጠር', 'Herrega uumi');
  String get alreadyHaveAccount =>
      _pick('Already have an account? ', 'መለያ አለዎት? ', 'Herrega qabduu? ');

  // Auth — 10 Login Lockout
  String lockedFor(String timer) =>
      _pick('Locked for $timer', 'ለ $timer ተቆልፏል', 'Daqiiqaa $timer cufameera');
  String failedAttempts(int count) => _pick(
        '$count failed attempts',
        '$count ያልተሳኩ ሙከራዎች',
        'Yaalii hin milkoofne $count',
      );
  String signInLocked(String timer) => _pick(
        'Sign In Locked ($timer)',
        'መግባት ተቆልፏል ($timer)',
        'Seenuun Cufameera ($timer)',
      );
  String get recoverViaSmsOtp =>
      _pick('Recover via SMS OTP', 'በ SMS OTP መልስ', 'SMS OTP dhaan deebisi');

  // Validation
  String get invalidPhoneError => _pick(
        'Enter a valid Ethiopian phone number (e.g. 911 234 567).',
        'ትክክለኛ የኢትዮጵያ ስልክ ቁጥር ያስገቡ።',
        'Lakkoofsa bilbilaa Itoophiyaa sirrii galchi.',
      );
  String get invalidPasswordError => _pick(
        'Password must be at least 8 characters.',
        'የይለፍ ቃል ቢያንስ 8 ቁምፊዎች መሆን አለበት።',
        'Jechi darbii yoo xiqqaate arfii 8 ta\'uu qaba.',
      );
  String get requiredNameError => _pick(
        'Enter your full name.',
        'ሙሉ ስምዎን ያስገቡ።',
        'Maqaa guutuu kee galchi.',
      );

  // Trips — 03 Search Trips & Details
  String get findIntercityTrip => _pick(
        'Find an Intercity Trip',
        '1. ጉዞ ፈልግ',
        'Imala Magaalaa Gidduu Barbaadi',
      );
  String get originStation =>
      _pick('Origin Station', 'መነሻ', 'Bakka Ka\'umsaa');
  String get destination => _pick('Destination', 'መድረሻ', 'Bakka Gahumsaa');
  String get travelDate => _pick('Travel Date', 'የጉዞ ቀን', 'Guyyaa Imalaa');
  String get searchTrips =>
      _pick('Search Trips', 'ጉዞዎችን ፈልግ', 'Imala Barbaadi');
  String get officialMolFares =>
      _pick('Official MoL fares', 'ኦፊሴላዊ የታሪፍ ዋጋ', 'Gatii seeraa MoL');
  String tripsCount(int count) => _pick(
        count == 1 ? '1 trip' : '$count trips',
        '$count ጉዞዎች',
        count == 1 ? 'Imala 1' : 'Imala $count',
      );
  String seatsLeft(int count) =>
      _pick('$count left', '$count ቀሪ', '$count hafe');
  String get statusBoarding => _pick('Boarding', 'በመሳፈር ላይ', 'Fe\'aa jira');
  String get statusAnnounced =>
      _pick('Announced', 'የተገለጸ', 'Beeksifameera');
  String get statusDeparted => _pick('Departed', 'ተነስቷል', 'Ka\'eera');
  String get statusPaid => _pick('PAID', 'ተከፍሏል', 'KAFALAME');
  String get statusCancelled => _pick('CANCELLED', 'ተሰርዟል', 'HAQAMEERA');
  String get statusOfflinePass =>
      _pick('OFFLINE PASS', 'ከመስመር ውጭ ቲኬት', 'TIKEETII OFFLINE');
  String get tripDetailsTitle =>
      _pick('Trip Details', 'የጉዞ ዝርዝር', 'Bal\'ina Imalaa');
  String get selectSeatCta =>
      _pick('Select Seat', 'ወንበር ምረጥ', 'Teessuma Filadhu');

  // Trips — 07 Request a Trip
  String get noTripsFound =>
      _pick('No trips found', 'ምንም ጉዞ አልተገኘም', 'Imalli hin argamne');
  String noTripsAtTime(String time) =>
      _pick('No trips at $time', 'በ $time ጉዞ የለም', 'Sa\'aatii $time irratti imalli hin jiru');
  String get requestTripSubtitle => _pick(
        'Request a Trip (Demand Signal)',
        'ጉዞ ይጠይቁ (የፍላጎት መልዕክት)',
        'Imala Gaafadhu (Mallattoo Fedhii)',
      );
  String get preferredDateTimeWindow => _pick(
        'Preferred Date & Time Window',
        'የሚፈለግ ቀንና ሰዓት',
        'Guyyaa fi Sa\'aatii Filatame',
      );
  String get seatsNeeded =>
      _pick('Seats Needed', 'የሚያስፈልጉ ወንበሮች', 'Teessuma Barbaachisu');
  String get submitTripRequest =>
      _pick('Submit Trip Request', 'የጉዞ ጥያቄ ላክ', 'Gaaffii Imalaa Ergi');
  String get openDemandNote => _pick(
        'Open Demand · Drivers see route demand',
        'ክፍት ፍላጎት · አሽከርካሪዎች መስመሩን ያያሉ',
        'Fedhii Banaa · Konkolaachiftoonni ni argu',
      );
  String get tripRequestSubmitted => _pick(
        'Trip request submitted. Drivers on this corridor can see your demand.',
        'የጉዞ ጥያቄዎ ተልኳል። አሽከርካሪዎች ፍላጎትዎን ያያሉ።',
        'Gaaffiin imalaa ergameera.',
      );

  // Reservations — 04 Seat Map & 09 Conflict
  String get seatLegendFree => _pick('Free', 'ክፍት', 'Banaa');
  String get seatLegendLocked => _pick('Locked', 'ተይዟል', 'Qabame');
  String get seatLegendTaken => _pick('Taken', 'ተወስዷል', 'Fudhatame');
  String get seatLegendSelected => _pick('Selected', 'የተመረጠ', 'Filatame');
  String get driverLabel => _pick('Driver', 'አሽከርካሪ', 'Konkolaachisaa');
  String get aisleLabel => _pick('AISLE', 'መተላለፊያ', 'DAANDII');
  String continueToPay(int amountEtb) => _pick(
        'Continue to Pay · ${fareText(amountEtb)}',
        'ለመክፈል ቀጥል · ${fareText(amountEtb)}',
        'Kaffaluuf Itti Fufi · ${fareText(amountEtb)}',
      );
  String get releaseSeat => _pick('Release Seat', 'ወንበር ልቀቅ', 'Teessuma Gadi Dhiisi');
  String seatJustTaken(int seatNo) => _pick(
        'Seat S$seatNo Just Taken',
        'ወንበር S$seatNo ተይዟል',
        'Teessumni S$seatNo Qabameera',
      );
  String get selectAnotherFreeSeat => _pick(
        'Select another free seat',
        'ሌላ ክፍት ወንበር ይምረጡ',
        'Teessuma banaa biraa filadhu',
      );
  String get holdExpiredTitle => _pick(
        '10m hold expired — no funds charged',
        'የ10 ደቂቃ ጊዜ አልቋል — ምንም ገንዘብ አልተቆረጠም',
        'Yeroon daqiiqaa 10 darbeera — maallaqni hin muramne',
      );
  String get holdExpiredBody => _pick(
        'Pick an available seat above to retry Telebirr payment.',
        'ክፍያውን እንደገና ለመሞከር ክፍት ወንበር ይምረጡ።',
        'Kaffaltii irra deebi\'uuf teessuma banaa filadhu.',
      );
  String pickSuggestedSeat(int seatNo) => _pick(
        'Pick Seat S$seatNo',
        'ወንበር S$seatNo ምረጥ',
        'Teessuma S$seatNo Filadhu',
      );

  // Payments — 05 Checkout
  String get checkoutTitle => _pick('Checkout', 'ክፍያ', 'Kaffaltii');
  String seatHeld(int seatNo) =>
      _pick('Seat S$seatNo held', 'ወንበር S$seatNo ተይዟል', 'Teessumni S$seatNo qabameera');
  String get payWith => _pick('Pay With', 'በዚህ ይክፈሉ', 'Kanaan Kaffali');
  String get telebirr => _pick('Telebirr', 'ቴሌብር', 'Telebirr');
  String get cbeBirr => _pick('CBE Birr', 'ሲቢኢ ብር', 'CBE Birr');
  String get walletPhoneLabel => _pick(
        'Telebirr / Wallet Phone',
        'የቴሌብር / ዋሌት ስልክ ቁጥር',
        'Bilbila Telebirr / Wallet',
      );
  String get mobileMoneyOnly => _pick(
        'Digital payment only · Cash at station is not accepted',
        'ዲጂታል ክፍያ ብቻ · ጣቢያ ላይ በጥሬ ገንዘብ ክፍያ የለም',
        'Kaffaltii dijitaalaa qofa · Buufatatti maallaqaan hin kaffalamu',
      );
  String payViaProvider(int amountEtb, String provider) => _pick(
        'Pay ${fareText(amountEtb)} via $provider',
        '${fareText(amountEtb)} በ $provider ይክፈሉ',
        '${fareText(amountEtb)} $provider dhaan kaffali',
      );
  String get awaitingPayment => _pick(
        'Confirm the prompt on your phone...',
        'በስልክዎ ላይ ክፍያውን ያረጋግጡ...',
        'Bilbila kee irratti kaffaltii mirkaneessi...',
      );

  // Tickets — 06 My Tickets & 11 Cancellation / Refund
  String get departLabel => _pick('DEPART', 'መነሻ ሰዓት', 'KA\'UMSA');
  String get seatLabel => _pick('SEAT', 'ወንበር', 'TEESSUMA');
  String get plateLabel => _pick('PLATE', 'ታርጋ', 'TAARGA');
  String get offlineReady =>
      _pick('Offline Ready', 'ያለ ኢንተርኔት ዝግጁ', 'Offline Qophii');
  String get cancelTrip => _pick('Cancel Trip', 'ጉዞ ሰርዝ', 'Imala Haqi');
  String get filterConfirmed => _pick('Confirmed', 'የተረጋገጠ', 'Mirkaneeffame');
  String get filterAll => _pick('All', 'ሁሉም', 'Hunda');
  String get noTicketsYet => _pick(
        'No tickets yet',
        'እስካሁን ምንም ቲኬት የለም',
        'Tikeetiin hin jiru',
      );
  String get seatReleasedStep =>
      _pick('Seat Released', 'ወንበር ተለቋል', 'Teessumni gadi dhiifame');
  String seatUnlockedDetail(int seatNo) => _pick(
        'Seat S$seatNo unlocked',
        'ወንበር S$seatNo ክፍት ሆኗል',
        'Teessumni S$seatNo banameera',
      );
  String get refundPendingStep => _pick(
        'Telebirr Refund Pending',
        'የቴሌብር ተመላሽ በሂደት ላይ',
        'Deebi\'uun Telebirr eegamaa jira',
      );
  String get refundCompletedStep =>
      _pick('Completed', 'ተጠናቋል', 'Xumurameera');
  String ticketBookedCode(String code) => _pick(
        'Seat booked! Code: $code',
        'ቦታ ተይዟል፡፡ ኮድ፡- $code',
        'Teessumni qabameera! Koodii: $code',
      );

  // Profile — FE-143
  String get profileTitle => _pick('Profile', 'መገለጫ', 'Eenyummaa');
  String get editProfile => _pick('Edit Profile', 'መገለጫ አርም', 'Eenyummaa gulaali');
  String get tripHistory => _pick('Trip History', 'የጉዞ ታሪክ', 'Seenaa Imalaa');
  String get noTripHistory => _pick(
        'No past trips yet',
        'እስካሁን ያለፈ ጉዞ የለም',
        'Seenaan imalaa hin jiru',
      );
  String get logout => _pick('Log out', 'ውጣ', 'Ba\'i');
  String get profileSaved => _pick(
        'Profile updated.',
        'መገለጫው ተዘምኗል።',
        'Eenyummaan haaromfameera.',
      );
}
