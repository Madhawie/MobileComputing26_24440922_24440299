// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Tamil (`ta`).
class AppLocalizationsTa extends AppLocalizations {
  AppLocalizationsTa([String locale = 'ta']) : super(locale);

  @override
  String get appName => 'Little Bloom';

  @override
  String get chooseLanguage => 'உங்கள் மொழியைத் தேர்ந்தெடுக்கவும்';

  @override
  String get whoAreYou => 'நீங்கள் யார்?';

  @override
  String get roleMother => 'நான் ஒரு தாய்';

  @override
  String get rolePhm => 'நான் குடும்பநல உத்தியோகத்தர் (PHM)';

  @override
  String get roleAdmin => 'நான் நிர்வாகி (சுகாதார வைத்திய அதிகாரி அலுவலகம்)';

  @override
  String get continueLabel => 'தொடரவும்';

  @override
  String get save => 'சேமிக்கவும்';

  @override
  String get cancel => 'ரத்துசெய்';

  @override
  String get boy => 'ஆண் குழந்தை';

  @override
  String get girl => 'பெண் குழந்தை';

  @override
  String get offlineSaved =>
      'சிக்னல் இல்லை – இந்தத் தொலைபேசியில் சேமிக்கப்பட்டது';

  @override
  String get sendNow => 'இப்போது அனுப்பு';

  @override
  String pendingChanges(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count மாற்றங்கள் அனுப்பக் காத்திருக்கின்றன',
      one: '1 மாற்றம் அனுப்பக் காத்திருக்கிறது',
      zero: 'அனைத்தும் அனுப்பப்பட்டது',
    );
    return '$_temp0';
  }

  @override
  String get lowBirthWeight => 'குறைந்த பிறப்பு எடை (2.5 கி.கி.க்கு குறைவு)';

  @override
  String get highBloodPressure => 'இரத்த அழுத்தம் அதிகமாக உள்ளது';

  @override
  String get changeLanguage => 'மொழியை மாற்று';

  @override
  String get roleMotherHint =>
      'உங்கள் பிள்ளைகளின் சுகாதாரப் பதிவைப் பார்க்கவும்';

  @override
  String get rolePhmHint => 'களப்பணி · சிக்னல் இல்லாமலும் இயங்கும்';

  @override
  String get roleAdminHint => 'சு.வை.அ. அலுவலகம் · PIN மூலம் உள்நுழைக';

  @override
  String get welcome => 'Little Bloom-க்கு வரவேற்கிறோம்';

  @override
  String get welcomeHint => 'தாய்மார் மற்றும் பிள்ளைகளின் சுகாதாரப் பதிவுகள்';

  @override
  String get yourMobileNumber => 'உங்கள் கைபேசி இலக்கம்';

  @override
  String get motherMobileNumber => 'தாயின் கைபேசி இலக்கம்';

  @override
  String get mobileNumber => 'கைபேசி இலக்கம்';

  @override
  String get sendCode => 'குறியீட்டை அனுப்பு';

  @override
  String get invalidPhone =>
      'இலங்கை கைபேசி இலக்கத்தை உள்ளிடவும், எ.கா. 076 482 3310';

  @override
  String get phoneNotRegisteredMother =>
      'இந்த இலக்கம் பதிவு செய்யப்படவில்லை. அதைச் சேர்க்க உங்கள் குடும்பநல உத்தியோகத்தரிடம் கேளுங்கள்.';

  @override
  String get phoneNotRegisteredStaff =>
      'இந்த இலக்கம் பதிவு செய்யப்படவில்லை. அதைச் சேர்க்க சு.வை.அ. அலுவலகத்திடம் கேளுங்கள்.';

  @override
  String get noSignal =>
      'சிக்னல் இல்லை. சிக்னல் கிடைத்ததும் மீண்டும் முயற்சிக்கவும்.';

  @override
  String get somethingWrong => 'ஏதோ தவறு நடந்தது. மீண்டும் முயற்சிக்கவும்.';

  @override
  String get enterCode => 'குறியீட்டை உள்ளிடவும்';

  @override
  String codeSentTo(String phone) {
    return '$phone இலக்கத்திற்கு 6 இலக்கக் குறியீட்டை SMS மூலம் அனுப்பினோம்';
  }

  @override
  String get checkCode => 'குறியீட்டைச் சரிபார்';

  @override
  String get resendCode => 'குறியீட்டை மீண்டும் அனுப்பு';

  @override
  String get wrongCode =>
      'அந்தக் குறியீடு சரியில்லை. SMS-ஐப் பார்த்து மீண்டும் முயற்சிக்கவும்.';

  @override
  String get wrongRoleMother =>
      'இந்த இலக்கம் ஊழியர் கணக்கிற்கு உரியது. திரும்பிச் சென்று PHM அல்லது சு.வை.அ. அலுவலகத்தைத் தேர்ந்தெடுக்கவும்.';

  @override
  String otherUserUnsent(int count) {
    return 'இந்தத் தொலைபேசியில் முந்தைய பயனரின் அனுப்பப்படாத $count மாற்றங்கள் இன்னும் உள்ளன. அவர் முதலில் உள்நுழைந்து அவற்றை அனுப்ப வேண்டும்.';
  }

  @override
  String get wrongRoleStaff =>
      'இந்த இலக்கம் ஒரு தாய்க்கு உரியது. திரும்பிச் சென்று \"நான் ஒரு தாய்\" என்பதைத் தேர்ந்தெடுக்கவும்.';

  @override
  String get setPinTitle => '4 இலக்க PIN-ஐத் தேர்ந்தெடுக்கவும்';

  @override
  String get setPinHelp =>
      'சிக்னல் இல்லாதபோதும் இந்தத் தொலைபேசியில் செயலியைத் திறக்க இதைப் பயன்படுத்துவீர்கள்.';

  @override
  String get confirmPinTitle => 'PIN-ஐ மீண்டும் தட்டச்சு செய்யவும்';

  @override
  String get pinsDoNotMatch =>
      'இரண்டு PIN-களும் வேறுபட்டவை. மீண்டும் தொடங்கவும்.';

  @override
  String get enterPin => 'உங்கள் PIN-ஐ உள்ளிடவும்';

  @override
  String wrongPin(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'தவறான PIN. இன்னும் $count முயற்சிகள் உள்ளன.',
      one: 'தவறான PIN. இன்னும் 1 முயற்சி உள்ளது.',
    );
    return '$_temp0';
  }

  @override
  String get pinLockedOut =>
      'அதிகமான தவறான முயற்சிகள். SMS குறியீட்டுடன் மீண்டும் உள்நுழையவும்.';

  @override
  String get forgotPin => 'PIN மறந்துவிட்டதா? SMS மூலம் உள்நுழைக';

  @override
  String get signOut => 'வெளியேறு';

  @override
  String signOutUnsent(int count) {
    return 'அனுப்பப்படாத $count மாற்றங்கள் உள்ளன. அவை இந்தத் தொலைபேசியில் இருக்கும்; மீண்டும் உள்நுழைந்த பின் அனுப்பப்படும்.';
  }

  @override
  String helloName(String name) {
    return 'வணக்கம், $name';
  }

  @override
  String get comingSoon => 'செயலியின் இந்தப் பகுதி உருவாக்கப்பட்டு வருகிறது.';

  @override
  String get today => 'இன்று';

  @override
  String get register => 'பதிவேடு';

  @override
  String get mothersTab => 'தாய்மார்';

  @override
  String get childrenTab => 'பிள்ளைகள்';

  @override
  String get searchHint => 'பெயர் அல்லது கைபேசி இலக்கம்';

  @override
  String get visitsDue => 'நிலுவையிலுள்ள கர்ப்பகால வருகைகள்';

  @override
  String get childrenToWeigh => 'நிறை அளக்க வேண்டிய பிள்ளைகள்';

  @override
  String get toWatch => 'கவனிக்க வேண்டியவை';

  @override
  String get nothingDue => 'இந்த வாரம் எதுவும் நிலுவையில் இல்லை.';

  @override
  String lastSyncAt(String time) {
    return 'கடைசியாக அனுப்பியது $time';
  }

  @override
  String get neverSynced => 'இன்னும் சேவையகத்திற்கு அனுப்பப்படவில்லை';

  @override
  String pregnantWeeks(int weeks) {
    return 'கர்ப்பம் · $weeks வாரங்கள்';
  }

  @override
  String dueOn(String date) {
    return 'எதிர்பார்க்கும் திகதி $date';
  }

  @override
  String childrenCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count பிள்ளைகள்',
      one: '1 பிள்ளை',
      zero: 'பிள்ளைகள் இல்லை',
    );
    return '$_temp0';
  }

  @override
  String ageMonths(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count மாதங்கள்',
      one: '1 மாதம்',
      zero: 'புதிதாகப் பிறந்தது',
    );
    return '$_temp0';
  }

  @override
  String ageYears(int years, int months) {
    return '$years வ $months மா';
  }

  @override
  String get pregnancyVisits => 'கர்ப்பகால வருகைகள்';

  @override
  String get noVisitsYet => 'இன்னும் வருகைகள் பதிவு செய்யப்படவில்லை.';

  @override
  String get noChildrenYet => 'இன்னும் பிள்ளைகள் பதிவு செய்யப்படவில்லை.';

  @override
  String get notSentYet => 'இன்னும் அனுப்பப்படவில்லை';

  @override
  String nextVisitOn(String date) {
    return 'அடுத்த வருகை $date';
  }

  @override
  String daysLate(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count நாட்கள் தாமதம்',
      one: '1 நாள் தாமதம்',
    );
    return '$_temp0';
  }

  @override
  String get dueTodayLabel => 'இன்று நிலுவை';

  @override
  String dueInDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count நாட்களில்',
      one: 'நாளை',
    );
    return '$_temp0';
  }

  @override
  String get neverWeighed => 'இன்னும் நிறை அளக்கப்படவில்லை';

  @override
  String get lowBirthWeightShort => 'குறைந்த பிறப்பு எடை';

  @override
  String get highBpShort => 'உயர் இரத்த அழுத்தம்';

  @override
  String get noResults => 'யாரும் கிடைக்கவில்லை.';

  @override
  String weeksShort(int weeks) {
    return '$weeks வா';
  }

  @override
  String bpValue(int systolic, int diastolic) {
    return 'இ.அ. $systolic/$diastolic';
  }

  @override
  String kgValue(String kg) {
    return '$kg கி.கி.';
  }

  @override
  String get loadSampleData => 'மாதிரித் தரவை ஏற்று (சோதனைக்கு மட்டும்)';

  @override
  String get emptyRegister => 'உங்கள் பகுதியில் இன்னும் தாய்மார் இல்லை.';

  @override
  String get addMother => 'தாயைச் சேர்';

  @override
  String get saveMother => 'தாயைச் சேமி';

  @override
  String get saveAndAddChild => 'சேமித்து பிள்ளையைச் சேர்';

  @override
  String get fullName => 'முழுப் பெயர்';

  @override
  String get ageLabel => 'வயது';

  @override
  String get addressLabel => 'முகவரி';

  @override
  String get pregnantNow => 'இப்போது கர்ப்பமா?';

  @override
  String get yes => 'ஆம்';

  @override
  String get no => 'இல்லை';

  @override
  String get weeksPregnant => 'கர்ப்ப வாரங்கள்';

  @override
  String get dueDateLabel => 'எதிர்பார்க்கும் பிரசவ திகதி';

  @override
  String get phoneAlreadyRegistered =>
      'இந்தக் கைபேசி இலக்கம் ஏற்கனவே பதிவு செய்யப்பட்டுள்ளது.';

  @override
  String get requiredField => 'தயவுசெய்து இதை நிரப்பவும்';

  @override
  String numberBetween(String min, String max) {
    return '$min முதல் $max வரையான எண்ணை உள்ளிடவும்';
  }

  @override
  String get dateInFuture => 'திகதி எதிர்காலத்தில் இருக்க முடியாது.';

  @override
  String get addChild => 'பிள்ளையைச் சேர்';

  @override
  String get childName => 'பிள்ளையின் பெயர்';

  @override
  String get boyOrGirl => 'ஆண் அல்லது பெண்';

  @override
  String get sexChartHint =>
      'நீல அல்லது இளஞ்சிவப்பு CHDR வளர்ச்சி அட்டவணையைத் தீர்மானிக்கும்';

  @override
  String get dateOfBirth => 'பிறந்த திகதி';

  @override
  String get birthWeightKg => 'பிறப்பு எடை (கி.கி.)';

  @override
  String get lowBirthWeightWatch =>
      'குறைந்த பிறப்பு எடை (2.5 கி.கி.க்கு குறைவு). இந்தக் குழந்தை உங்கள் கவனிப்புப் பட்டியலில் சேர்க்கப்படும்.';

  @override
  String get olderThanFive =>
      'பிள்ளைகள் 5 வயது வரை மட்டுமே கண்காணிக்கப்படுவர்.';

  @override
  String get saveChild => 'பிள்ளையைச் சேமி';

  @override
  String get recordGrowth => 'வளர்ச்சியைப் பதிவு செய்';

  @override
  String get weightKgLabel => 'எடை (கி.கி.)';

  @override
  String get heightCmLabel => 'உயரம் (செ.மீ.), விரும்பினால்';

  @override
  String get dateLabel => 'திகதி';

  @override
  String get zoneNormal => 'பச்சை வலயம் · வயதுக்கேற்ற எடை';

  @override
  String get zoneModerate =>
      'செம்மஞ்சள் வலயம் · எடை குறைவு. உணவு ஆலோசனை வழங்கி 2 வாரங்களில் மீண்டும் நிறுக்கவும்.';

  @override
  String get zoneSevere =>
      'சிவப்பு வலயம் · மிகக் குறைந்த எடை. சு.வை.அ. சிகிச்சை நிலையத்திற்கு அனுப்பவும்.';

  @override
  String get zoneOverweight => 'பச்சை வலயத்திற்கு மேல் · வயதுக்கு அதிக எடை';

  @override
  String get zoneUnavailable =>
      'வளர்ச்சி வலயம் காட்டப்படவில்லை: WHO வளர்ச்சி அட்டவணை இன்னும் சேர்க்கப்படவில்லை.';

  @override
  String get recordVisit => 'கர்ப்பகால வருகையைப் பதிவு செய்';

  @override
  String get motherWeightKg => 'தாயின் எடை (கி.கி.)';

  @override
  String get bpTop => 'இ.அ. மேல் எண்';

  @override
  String get bpBottom => 'இ.அ. கீழ் எண்';

  @override
  String get bpOrder => 'மேல் எண் கீழ் எண்ணை விட அதிகமாக இருக்க வேண்டும்.';

  @override
  String get nextVisitLabel => 'அடுத்த வருகை';

  @override
  String get notesOptional => 'குறிப்புகள் (விரும்பினால்)';

  @override
  String get nextVisitAfter =>
      'அடுத்த வருகை இந்த வருகைக்குப் பிறகு இருக்க வேண்டும்.';

  @override
  String get beforeBirth => 'திகதி பிறந்த திகதிக்கு முன் இருக்க முடியாது.';

  @override
  String get recordVaccine => 'தடுப்பூசியைப் பதிவு செய்';

  @override
  String get vaccineLabel => 'தடுப்பூசி';

  @override
  String get doseLabel => 'அளவு';

  @override
  String get givenOnLabel => 'வழங்கிய திகதி';

  @override
  String get batchOptional => 'தொகுதி இலக்கம் (விரும்பினால்)';

  @override
  String get savedOnPhone =>
      'இந்தத் தொலைபேசியில் சேமிக்கப்பட்டது. சிக்னல் கிடைத்ததும் அனுப்பப்படும்.';

  @override
  String get checkRecords => 'பதிவைச் சரிபார்';

  @override
  String recordsToCheck(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'சரிபார்க்க வேண்டிய $count பதிவுகள்',
      one: 'சரிபார்க்க வேண்டிய 1 பதிவு',
    );
    return '$_temp0';
  }

  @override
  String get conflictSameField =>
      'இரண்டு தொலைபேசிகளில் ஒரே நேரத்தில் மாற்றப்பட்டது. புதிய மதிப்பு வைக்கப்பட்டது; மற்றது சேமிக்கப்பட்டது.';

  @override
  String get conflictDeleteVsUpdate =>
      'ஒரு தொலைபேசியில் நீக்கப்பட்டு மற்றொன்றில் மாற்றப்பட்டது. பதிவு வைக்கப்பட்டது.';

  @override
  String valueNow(String value) {
    return 'இப்போது: $value';
  }

  @override
  String otherValueFrom(String source, String value) {
    return 'மற்ற மதிப்பு ($source): $value';
  }

  @override
  String get fromYourPhone => 'உங்கள் தொலைபேசி';

  @override
  String get fromOtherDevice => 'வேறொரு தொலைபேசி';

  @override
  String get keepCurrent => 'அப்படியே வை';

  @override
  String get useOtherValue => 'மற்ற மதிப்பைப் பயன்படுத்து';

  @override
  String get nothingToCheck =>
      'சரிபார்க்க எதுவும் இல்லை. எல்லாப் பதிவுகளும் ஒத்துப்போகின்றன.';

  @override
  String get needSignalToDecide =>
      'தீர்மானிக்க சிக்னல் தேவை. சிக்னல் கிடைத்ததும் மீண்டும் முயற்சிக்கவும்.';

  @override
  String get shownFromPhone =>
      'இந்தத் தொலைபேசியிலிருந்து காட்டப்படுகிறது. சிக்னல் இருக்கும்போது புதுப்பிக்க கீழே இழுக்கவும்.';

  @override
  String get decisionSaved =>
      'சேமிக்கப்பட்டது. மற்ற தொலைபேசிகளுக்கு அடுத்த ஒத்திசைவில் கிடைக்கும்.';

  @override
  String get deletedLabel => 'நீக்கப்பட்டது';

  @override
  String get emptyValue => '(வெறுமை)';

  @override
  String get syncTab => 'ஒத்திசைவு';

  @override
  String get syncSubtitle =>
      'பதிவுகள் முதலில் இந்தத் தொலைபேசியில் சேமிக்கப்படும்';

  @override
  String get youAreOffline => 'நீங்கள் இணைப்பில் இல்லை';

  @override
  String get youAreOnline => 'சிக்னல் உள்ளது';

  @override
  String get sending => 'அனுப்புகிறது…';

  @override
  String get waitingToSend => 'அனுப்பக் காத்திருக்கிறது';

  @override
  String get notAccepted => 'சேவையகம் ஏற்கவில்லை';

  @override
  String get notAcceptedHelp =>
      'இந்தப் பதிவுகளைச் சரிபார்த்து மீண்டும் சேமிக்கவும்.';

  @override
  String get sendAutomatically => 'தானாக அனுப்பு';

  @override
  String get sendAutomaticallyHelp => 'சிக்னல் வந்தவுடன்';

  @override
  String syncDoneSummary(int sent, int received) {
    return 'அனுப்பியது $sent, பெற்றது $received.';
  }

  @override
  String get syncFailed =>
      'சேவையகத்தை அடைய முடியவில்லை. உங்கள் மாற்றங்கள் இந்தத் தொலைபேசியில் பாதுகாப்பாக உள்ளன, அடுத்த முறை அனுப்பப்படும்.';

  @override
  String get kindMother => 'தாய்';

  @override
  String get kindVisit => 'கர்ப்பகால வருகை';

  @override
  String get kindChild => 'குழந்தை';

  @override
  String get kindGrowth => 'வளர்ச்சி';

  @override
  String get kindVaccine => 'தடுப்பூசி';

  @override
  String get tabHome => 'முகப்பு';

  @override
  String get tabGrowth => 'வளர்ச்சி';

  @override
  String get tabVaccines => 'தடுப்பூசிகள்';

  @override
  String get tabAdvice => 'ஆலோசனை';

  @override
  String get myChildren => 'என் குழந்தைகள்';

  @override
  String get comingUp => 'வரவிருப்பவை';

  @override
  String get myPregnancy => 'என் கர்ப்பம்';

  @override
  String weeksPregnantNow(int weeks) {
    return '$weeks வார கர்ப்பம்';
  }

  @override
  String tipFor(String name) {
    return '$name க்கான குறிப்பு';
  }

  @override
  String get call1990 => '1990 அழைக்கவும் · சுவ செரிய அம்புலன்ஸ்';

  @override
  String get dialFailed =>
      'தொலைபேசி செயலியைத் திறக்க முடியவில்லை. 1990 ஐ அழைக்கவும்.';

  @override
  String get noRecordsYet =>
      'உங்கள் குடும்ப சுகாதார மருத்துவமாது (PHM) உங்களைப் பதிவு செய்து தொலைபேசி ஒத்திசைந்த பின் பதிவுகள் இங்கே தோன்றும். ஒத்திசைக்க கீழே இழுக்கவும்.';

  @override
  String get notLinked =>
      'இந்த எண் இன்னும் தாயின் பதிவுடன் இணைக்கப்படவில்லை. உங்கள் PHM இடம் கேளுங்கள்.';

  @override
  String get weightCheck => 'எடை பரிசோதனை';

  @override
  String get antenatalClinic => 'கர்ப்பகால சிகிச்சை வருகை';

  @override
  String get childRecord => 'குழந்தைப் பதிவு';

  @override
  String bornOn(String date) {
    return 'பிறப்பு $date';
  }

  @override
  String get chdrNumberLabel => 'CHDR எண்';

  @override
  String get growthChart => 'வளர்ச்சி வரைபடம்';

  @override
  String get weightForAge => 'வயதுக்கேற்ற எடை';

  @override
  String latestWeight(String weight, String date) {
    return 'கடைசி $weight · $date';
  }

  @override
  String get noMeasurements => 'இன்னும் எடை பதிவு செய்யப்படவில்லை.';

  @override
  String get measurements => 'அளவீடுகள்';

  @override
  String get legendNormal => 'இயல்பு';

  @override
  String get legendBelow2 => '−2 SD க்குக் கீழ்';

  @override
  String get legendBelow3 => '−3 SD க்குக் கீழ்';

  @override
  String get legendAbove2 => '+2 SD க்கு மேல்';

  @override
  String get motherZoneNormal => 'இயல்பான வரம்பில் உள்ளது.';

  @override
  String get motherZoneModerate =>
      'இயல்பான வரம்பிற்குக் கீழ் உள்ளது. உங்கள் PHM உணவு ஆலோசனை வழங்கி விரைவில் மீண்டும் எடை பார்ப்பார்.';

  @override
  String get motherZoneSevere =>
      'இயல்பான வரம்பிற்கு மிகவும் கீழ் உள்ளது. விரைவில் MOH சிகிச்சை நிலையத்திற்குச் செல்லுங்கள் அல்லது உங்கள் PHM ஐச் சந்தியுங்கள்.';

  @override
  String get motherZoneOverweight =>
      'இயல்பான வரம்பிற்கு மேல் உள்ளது. ஆரோக்கியமான உணவு, விளையாட்டு பற்றி உங்கள் PHM இடம் கேளுங்கள்.';

  @override
  String vaccinesGivenOf(int given, int total) {
    return '$total இல் $given வருகைகள் முடிந்தன';
  }

  @override
  String get onTrack => 'சரியான பாதையில்';

  @override
  String get vaccinesLate =>
      'சில தடுப்பூசிகள் தாமதமாகியுள்ளன. சிகிச்சை நிலையத்திற்குச் செல்லுங்கள்.';

  @override
  String nextVaccine(String doses, String date) {
    return 'அடுத்து: $doses · $date';
  }

  @override
  String get allVaccinesGiven =>
      'அட்டவணையின் அனைத்து தடுப்பூசிகளும் வழங்கப்பட்டன.';

  @override
  String get atBirth => 'பிறப்பு';

  @override
  String atMonths(int months) {
    return '$months மாதங்கள்';
  }

  @override
  String atYears(int years) {
    return '$years ஆண்டுகள்';
  }

  @override
  String givenOn(String date) {
    return 'வழங்கியது $date';
  }

  @override
  String lateSince(String date) {
    return 'தாமதம் · உரிய நாள் $date';
  }

  @override
  String get scheduleSource => 'தேசிய நோய்த்தடுப்பு அட்டவணை, இலங்கை';

  @override
  String adviceFor(String name, String age) {
    return '$name க்கு · $age';
  }

  @override
  String get clinicVisits => 'சிகிச்சை வருகைகள்';

  @override
  String get notPregnant => 'கர்ப்பம் எதுவும் பதிவு செய்யப்படவில்லை.';

  @override
  String get lateChip => 'தாமதம்';

  @override
  String birthWeightValue(String weight) {
    return 'பிறப்பு எடை $weight';
  }

  @override
  String get tabOverview => 'மேலோட்டம்';

  @override
  String get tabMothers => 'தாய்மார்கள்';

  @override
  String get tabReports => 'அறிக்கைகள்';

  @override
  String get tabStaff => 'பணியாளர்கள்';

  @override
  String mohName(String name) {
    return 'MOH $name';
  }

  @override
  String get areaOverview => 'பகுதி மேலோட்டம்';

  @override
  String get childrenUnder5 => '5 வயதுக்குட்பட்ட குழந்தைகள்';

  @override
  String get pregnantMothers => 'கர்ப்பிணித் தாய்மார்கள்';

  @override
  String get weighingUpToDate => 'எடை பார்த்தல் சரியான நேரத்தில்';

  @override
  String get vaccinesOnTime => 'தடுப்பூசிகள் சரியான நேரத்தில்';

  @override
  String get phmAreas => 'PHM பகுதிகள்';

  @override
  String areaLine(int mothers, int children, int watch) {
    return '$mothers தாய்மார் · $children குழந்தைகள் · கவனிக்க $watch';
  }

  @override
  String lastRecordOn(String date) {
    return 'கடைசிப் பதிவு $date';
  }

  @override
  String quietDays(int days) {
    return '$days நாட்களாகப் புதிய பதிவுகள் இல்லை';
  }

  @override
  String countedOnPhone(String lastSync) {
    return 'இந்தத் தொலைபேசியிலுள்ள பதிவுகளிலிருந்து எண்ணப்பட்டது. $lastSync';
  }

  @override
  String get noAreaRecords =>
      'இன்னும் பதிவுகள் ஒத்திசைக்கப்படவில்லை. ஒத்திசைக்க கீழே இழுக்கவும்.';

  @override
  String get monthlyReport => 'மாதாந்த அறிக்கை';

  @override
  String get childrenWeighed => 'எடை பார்க்கப்பட்ட குழந்தைகள்';

  @override
  String get lowWeightCount => 'குறைந்த எடை (செம்மஞ்சள் அல்லது சிவப்பு)';

  @override
  String get vaccinesGiven => 'வழங்கப்பட்ட தடுப்பூசிகள்';

  @override
  String get childrenVaccinesLate => 'தடுப்பூசி தாமதமான குழந்தைகள்';

  @override
  String get pregnancyVisitsCount => 'கர்ப்பகால வருகைகள்';

  @override
  String get babiesBorn => 'பிறந்த குழந்தைகள்';

  @override
  String get copyReport => 'அறிக்கையை நகலெடு (CSV)';

  @override
  String get reportCopied =>
      'அறிக்கை நகலெடுக்கப்பட்டது. விரிதாள் அல்லது மின்னஞ்சலில் ஒட்டவும்.';

  @override
  String get reportNote =>
      'இந்தத் தொலைபேசிக்கு ஒத்திசைக்கப்பட்ட பதிவுகள் மட்டுமே எண்ணப்படும். இன்னும் பதிவுகளை அனுப்பாத பகுதி சேர்க்கப்படவில்லை.';

  @override
  String get staffAccounts => 'பணியாளர் கணக்குகள்';

  @override
  String get addStaffAccount => 'பணியாளர் கணக்கைச் சேர்';

  @override
  String get roleLabel => 'பங்கு';

  @override
  String get staffRolePhm => 'PHM';

  @override
  String get staffRoleSupervisor => 'மேற்பார்வையாளர்';

  @override
  String get staffRoleAdmin => 'நிர்வாகி';

  @override
  String get supervisorHelp =>
      'PHNS, SPHM அல்லது MOH: எல்லாப் பகுதிகளையும் பார்க்கலாம், பதிவுகளைத் திருத்தலாம், ஆனால் புதியவற்றைச் சேர்க்காது.';

  @override
  String get areaLabel => 'PHM பகுதி';

  @override
  String areaHint(String example) {
    return 'எ.கா. $example';
  }

  @override
  String areaRequired(String example) {
    return 'இந்த MOH இன் பகுதியைத் தேர்ந்தெடுக்கவும், எ.கா. $example.';
  }

  @override
  String get staffFirstSignIn =>
      'முதல் உள்நுழைவில் SMS குறியீடு கிடைக்கும், பின்னர் தங்கள் 4 இலக்க PIN ஐ அமைப்பார்கள்.';

  @override
  String get createAccount => 'கணக்கை உருவாக்கு';

  @override
  String get staffActive => 'செயலில்';

  @override
  String get staffBlocked => 'தடுக்கப்பட்டது';

  @override
  String get signOutPhones => 'எல்லாத் தொலைபேசிகளிலிருந்தும் வெளியேற்று';

  @override
  String signOutPhonesConfirm(String name) {
    return '$name ஐ எல்லாத் தொலைபேசிகளிலிருந்தும் வெளியேற்றவா? தொலைபேசி தொலைந்தால் இதைப் பயன்படுத்தவும். அனுப்பிய பதிவுகள் சேவையகத்தில் இருக்கும்.';
  }

  @override
  String phonesSignedOut(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count தொலைபேசிகள் வெளியேற்றப்பட்டன.',
      one: '1 தொலைபேசி வெளியேற்றப்பட்டது.',
      zero: 'எந்தத் தொலைபேசியும் உள்நுழையவில்லை.',
    );
    return '$_temp0';
  }

  @override
  String get staffNeedsSignal =>
      'பணியாளர் கணக்குகள் சேவையகத்தில் உள்ளன. சிக்னல் கிடைக்கும்போது மீண்டும் முயலவும்.';

  @override
  String get phoneHasAccount => 'இந்த மொபைல் எண்ணுக்கு ஏற்கனவே கணக்கு உள்ளது.';

  @override
  String get accountCreated =>
      'கணக்கு உருவாக்கப்பட்டது. அவர்கள் இப்போது உள்நுழையலாம்.';

  @override
  String get wholeMohArea => 'முழு MOH பகுதி';

  @override
  String get viewOnly =>
      'பார்வைக்கு மட்டும்: மேற்பார்வையாளர்கள் பதிவுகளைத் திருத்துவர், ஆனால் புதியவற்றைச் சேர்க்க மாட்டார்கள்.';
}
