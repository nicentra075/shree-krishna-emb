import 'locale_base.dart';

class HiINStrings implements LocaleStrings {
  @override
  String get appName => 'श्री कृष्ण कढ़ाई - प्रशासन';
  @override
  String get appVersion => 'v1.0.0';

  @override
  String get confirm => 'पुष्टि करें';
  @override
  String get cancel => 'रद्द करें';
  @override
  String get ok => 'ठीक है';
  @override
  String get dismiss => 'खारिज करें';
  @override
  String get back => 'वापस';
  @override
  String get next => 'अगला';
  @override
  String get delete => 'हटाएँ';
  @override
  String get edit => 'संपादित करें';
  @override
  String get save => 'सहेजें';
  @override
  String get retry => 'पुनः प्रयास करें';
  @override
  String get refresh => 'रीफ्रेश करें';
  @override
  String get loading => 'लोड हो रहा है...';
  @override
  String get error => 'त्रुटि';
  @override
  String get success => 'सफल';
  @override
  String get warning => 'चेतावनी';
  @override
  String get info => 'सूचना';
  @override
  String get close => 'बंद करें';
  @override
  String get add => 'जोड़ें';
  @override
  String get create => 'बनाएँ';
  @override
  String get update => 'अपडेट करें';
  @override
  String get view => 'देखें';
  @override
  String get export => 'निर्यात करें';
  @override
  String get import_ => 'आयात करें';
  @override
  String get search => 'खोजें';
  @override
  String get filter => 'फिल्टर करें';
  @override
  String get sort => 'क्रमबद्ध करें';
  @override
  String get settings => 'सेटिंग्स';

  @override
  String get dashboard => 'डैशबोर्ड';
  @override
  String get adminDashboard => 'एडमिन डैशबोर्ड';
  @override
  String get dashboardWelcome => 'प्रशासन डैशबोर्ड में आपका स्वागत है';
  @override
  String get totalOrders => 'कुल ऑर्डर';
  @override
  String get totalRevenue => 'कुल राजस्व';
  @override
  String get totalUsers => 'कुल उपयोगकर्ता';
  @override
  String get totalProducts => 'कुल उत्पाद';
  @override
  String get recentOrders => 'हाल के ऑर्डर';
  @override
  String get recentActivity => 'हाल की गतिविधि';
  @override
  String get newDesign => 'नया डिज़ाइन';
  @override
  String get by => 'द्वारा';
  @override
  String get justNow => 'अभी';
  @override
  String minutesAgo(int minutes) => '$minutes मिनट पहले';
  @override
  String hoursAgo(int hours) => '$hours घंटे पहले';
  @override
  String daysAgo(int days) => '$days दिन पहले';
  @override
  String get analytics => 'विश्लेषण';
  @override
  String get statistics => 'आंकड़े';

  @override
  String get products => 'उत्पाद';
  @override
  String get manageProducts => 'उत्पाद प्रबंधित करें';
  @override
  String get addProduct => 'उत्पाद जोड़ें';
  @override
  String get editProduct => 'उत्पाद संपादित करें';
  @override
  String get productName => 'उत्पाद नाम';
  @override
  String get productDescription => 'विवरण';
  @override
  String get productPrice => 'कीमत';
  @override
  String get productCategory => 'श्रेणी';
  @override
  String get productStock => 'स्टॉक';
  @override
  String get productImage => 'उत्पाद छवि';
  @override
  String get productStatus => 'स्थिति';
  @override
  String get active => 'सक्रिय';
  @override
  String get inactive => 'निष्क्रिय';
  @override
  String get allLabel => 'सभी';
  @override
  String get perPage => 'प्रति पृष्ठ';
  @override
  String get mediaLibrary => 'मीडिया लाइब्रेरी';
  @override
  String get uploadImages => 'अपलोड करें';
  @override
  String get uploading => 'अपलोड हो रहा है';
  @override
  String uploadingPercent(int percent) => 'अपलोड हो रहा है $percent%';
  @override
  String uploadingBatch(int done, int total, int percent) =>
      'अपलोड हो रहा है $done/$total · $percent%';
  @override
  String get dragDropHint =>
      'छवियाँ यहाँ खींचें और छोड़ें, या एक साथ जोड़ने के लिए अपलोड का उपयोग करें।';
  @override
  String get useImage => 'उपयोग करें';
  @override
  String get chooseFromLibrary => 'लाइब्रेरी से चुनें';
  @override
  String get addImage => 'छवि जोड़ें';
  @override
  String get changeImage => 'छवि बदलें';
  @override
  String get uploadFromDevice => 'डिवाइस से अपलोड करें';
  @override
  String get selectFromDevice => 'डिवाइस से चुनें';
  @override
  String get selected => 'चयनित';
  @override
  String get designFiles => 'डिज़ाइन फ़ाइलें';
  @override
  String get designFileLibrary => 'डिज़ाइन फ़ाइल लाइब्रेरी';
  @override
  String get uploadDesignFiles => 'डिज़ाइन फ़ाइलें अपलोड करें';
  @override
  String get addDesignFile => 'फ़ाइल जोड़ें';
  @override
  String get useFile => 'उपयोग करें';
  @override
  String get alsoDeleteCategoriesDesigns =>
      'इसकी श्रेणियाँ और डिज़ाइन भी हटाएँ';
  @override
  String get alsoDeleteDesigns => 'इसके डिज़ाइन भी हटाएँ';
  @override
  String get deleteImpactTitle => 'क्या होगा';
  @override
  String get deleteCollectionOnlyNote =>
      'केवल यह संग्रह हटाया जाएगा। इसकी श्रेणियाँ और डिज़ाइन बने रहेंगे पर असंबद्ध हो '
      'जाएँगे — वे किसी भी संग्रह के अंतर्गत नहीं दिखेंगे, और इस संग्रह से जुड़ा कोई भी '
      'होम सेक्शन खाली दिखेगा।';
  @override
  String get deleteCollectionCascadeNote =>
      'यह संग्रह और इसकी सभी श्रेणियाँ व डिज़ाइन ऐप से स्थायी रूप से हटा दिए जाएँगे। '
      'इसे पूर्ववत नहीं किया जा सकता।';
  @override
  String get deleteCategoryOnlyNote =>
      'केवल यह श्रेणी हटाई जाएगी। इसके डिज़ाइन बने रहेंगे पर असंबद्ध हो जाएँगे — वे किसी '
      'भी श्रेणी के अंतर्गत नहीं दिखेंगे, और इस श्रेणी से जुड़ा कोई भी होम सेक्शन खाली दिखेगा।';
  @override
  String get deleteCategoryCascadeNote =>
      'यह श्रेणी और इसके सभी डिज़ाइन ऐप से स्थायी रूप से हटा दिए जाएँगे। इसे पूर्ववत '
      'नहीं किया जा सकता।';
  @override
  String get noProducts => 'कोई उत्पाद नहीं मिला';
  @override
  String get productAdded => 'उत्पाद सफलतापूर्वक जोड़ा गया';
  @override
  String get productUpdated => 'उत्पाद सफलतापूर्वक अपडेट किया गया';
  @override
  String get productDeleted => 'उत्पाद सफलतापूर्वक हटाया गया';

  @override
  String get orders => 'ऑर्डर';
  @override
  String get manageOrders => 'ऑर्डर प्रबंधित करें';
  @override
  String get orderID => 'ऑर्डर आईडी';
  @override
  String get orderDate => 'ऑर्डर की तारीख';
  @override
  String get orderStatus => 'स्थिति';
  @override
  String get orderTotal => 'कुल';
  @override
  String get orderCustomer => 'ग्राहक';
  @override
  String get orderDetails => 'ऑर्डर विवरण';
  @override
  String get orderItems => 'आइटम';
  @override
  String get shippingAddress => 'शिपिंग पता';
  @override
  String get billingAddress => 'बिलिंग पता';
  @override
  String get paymentMethod => 'भुगतान विधि';
  @override
  String get trackingNumber => 'ट्रैकिंग नंबर';
  @override
  String get pending => 'लंबित';
  @override
  String get processing => 'प्रसंस्करण';
  @override
  String get shipped => 'भेजा गया';
  @override
  String get delivered => 'पहुंचाया गया';
  @override
  String get cancelled => 'रद्द किया गया';
  @override
  String get returned => 'लौटाया गया';
  @override
  String get noOrders => 'कोई ऑर्डर नहीं मिला';
  @override
  String get orderUpdated => 'ऑर्डर सफलतापूर्वक अपडेट किया गया';

  @override
  String get users => 'उपयोगकर्ता';
  @override
  String get manageUsers => 'उपयोगकर्ता प्रबंधित करें';
  @override
  String get userName => 'उपयोगकर्ता नाम';
  @override
  String get userEmail => 'ईमेल';
  @override
  String get userPhone => 'फोन';
  @override
  String get userStatus => 'स्थिति';
  @override
  String get userJoinDate => 'शामिल होने की तारीख';
  @override
  String get userOrders => 'ऑर्डर';
  @override
  String get userDetails => 'उपयोगकर्ता विवरण';
  @override
  String get blockUser => 'उपयोगकर्ता को ब्लॉक करें';
  @override
  String get unblockUser => 'उपयोगकर्ता को अनब्लॉक करें';
  @override
  String get noUsers => 'कोई उपयोगकर्ता नहीं मिला';

  @override
  String get categories => 'श्रेणियाँ';
  @override
  String get manageCategories => 'श्रेणियाँ प्रबंधित करें';
  @override
  String get addCategory => 'श्रेणी जोड़ें';
  @override
  String get categoryName => 'श्रेणी का नाम';
  @override
  String get categoryDescription => 'विवरण';
  @override
  String get categoryImage => 'श्रेणी छवि';
  @override
  String get noCategories => 'कोई श्रेणी नहीं मिली';
  @override
  String get categoryAdded => 'श्रेणी सफलतापूर्वक जोड़ी गई';
  @override
  String get categoryUpdated => 'श्रेणी सफलतापूर्वक अपडेट की गई';
  @override
  String get categoryDeleted => 'श्रेणी सफलतापूर्वक हटाई गई';

  @override
  String get themeConfiguration => 'थीम कॉन्फ़िगरेशन';
  @override
  String get manageTheme => 'ऐप थीम प्रबंधित करें';
  @override
  String get primaryColor => 'प्राथमिक रंग';
  @override
  String get secondaryColor => 'माध्यमिक रंग';
  @override
  String get accentColor => 'अभिव्यक्ति रंग';
  @override
  String get fontFamily => 'फ़ॉन्ट परिवार';
  @override
  String get borderRadius => 'सीमा त्रिज्या';
  @override
  String get spacing => 'रिक्ति';
  @override
  String get darkMode => 'डार्क मोड';
  @override
  String get lightMode => 'लाइट मोड';
  @override
  String get themeUpdated => 'थीम सफलतापूर्वक अपडेट किया गया';
  @override
  String get previewChanges => 'परिवर्तन प्रिव्यू करें';
  @override
  String get applyChanges => 'परिवर्तन लागू करें';

  @override
  String get reports => 'रिपोर्ट';
  @override
  String get generateReport => 'रिपोर्ट बनाएँ';
  @override
  String get salesReport => 'बिक्रय रिपोर्ट';
  @override
  String get userReport => 'उपयोगकर्ता रिपोर्ट';
  @override
  String get inventoryReport => 'इन्वेंटरी रिपोर्ट';
  @override
  String get dateRange => 'तारीख रेंज';
  @override
  String get from => 'से';
  @override
  String get to => 'तक';
  @override
  String get download => 'डाउनलोड करें';
  @override
  String get noData => 'कोई डेटा उपलब्ध नहीं';

  @override
  String get appearance => 'दिखावट';
  @override
  String get systemDefault => 'सिस्टम डिफ़ॉल्ट';
  @override
  String get languageEnglish => 'English';
  @override
  String get languageHindi => 'हिन्दी (Hindi)';
  @override
  String get languageChanged => 'भाषा बदल दी गई';

  @override
  String get adminPanel => 'एडमिन पैनल';
  @override
  String get approvalQueue => 'अनुमोदन कतार';
  @override
  String get designStore => 'डिज़ाइन स्टोर';
  @override
  String get userManagement => 'उपयोगकर्ता प्रबंधन';
  @override
  String get transactions => 'लेन-देन';
  @override
  String get platformFees => 'प्लेटफ़ॉर्म शुल्क';
  @override
  String get payouts => 'भुगतान';
  @override
  String get support => 'सहायता';
  @override
  String get searchPlaceholder => 'डिज़ाइनर, डिज़ाइन या लेन-देन खोजें...';
  @override
  String get insightsTitle => 'श्री कृष्ण इनसाइट्स';
  @override
  String get approvedDesigns => 'अनुमोदित डिज़ाइन';

  @override
  String get appSettings => 'ऐप सेटिंग्स';
  @override
  String get generalSettings => 'सामान्य सेटिंग्स';
  @override
  String get securitySettings => 'सुरक्षा सेटिंग्स';
  @override
  String get notificationSettings => 'सूचना सेटिंग्स';
  @override
  String get emailNotifications => 'ईमेल सूचनाएँ';
  @override
  String get pushNotifications => 'पुश सूचनाएँ';
  @override
  String get currency => 'मुद्रा';
  @override
  String get timezone => 'समय क्षेत्र';
  @override
  String get language => 'भाषा';
  @override
  String get settingsSaved => 'सेटिंग्स सफलतापूर्वक सहेजी गई';

  @override
  String get fieldRequired => 'यह फील्ड आवश्यक है';
  @override
  String get invalidEmail => 'कृपया एक वैध ईमेल दर्ज करें';
  @override
  String get invalidPhone => 'कृपया एक वैध फोन नंबर दर्ज करें';
  @override
  String get invalidPrice => 'कृपया एक वैध कीमत दर्ज करें';
  @override
  String get invalidQuantity => 'कृपया एक वैध मात्रा दर्ज करें';
  @override
  String get serverError => 'सर्वर त्रुटि। कृपया पुनः प्रयास करें';
  @override
  String get unknownError => 'एक अज्ञात त्रुटि हुई';
  @override
  String get networkError => 'नेटवर्क त्रुटि। अपना कनेक्शन जांचें';

  @override
  String get confirmDelete => 'क्या आप निश्चित हैं?';
  @override
  String get confirmDeleteMessage => 'यह कार्रवाई पूर्ववत नहीं की जा सकती।';
  @override
  String get deleteSuccess => 'सफलतापूर्वक हटाया गया';
  @override
  String get deleteError => 'हटाने में विफल। कृपया पुनः प्रयास करें';

  @override
  String get logout => 'लॉगआउट करें';
  @override
  String get logoutConfirmTitle => 'लॉगआउट करें?';
  @override
  String get logoutConfirmMessage =>
      'एडमिन पैनल तक पहुँचने के लिए आपको फिर से साइन इन करना होगा।';
  @override
  String get login => 'लॉगिन करें';
  @override
  String get email => 'ईमेल';
  @override
  String get password => 'पासवर्ड';
  @override
  String get forgotPassword => 'पासवर्ड भूल गए?';
  @override
  String get resetPassword => 'पासवर्ड रीसेट करें';
  @override
  String get changePassword => 'पासवर्ड बदलें';
  @override
  String get profile => 'प्रोफाइल';
  @override
  String get editProfile => 'प्रोफाइल संपादित करें';
  @override
  String get aboutUs => 'हमारे बारे में';
  @override
  String get contactSupport => 'समर्थन से संपर्क करें';
  @override
  String get help => 'मदद';
  @override
  String get documentation => 'प्रलेखन';

  @override
  String get splashTitle => 'श्री कृष्ण कढ़ाई';
  @override
  String get splashWelcomeTo => 'में आपका स्वागत है';
  @override
  String get splashTagline => 'आसानी से अपने कढ़ाई व्यवसाय का प्रबंधन करें';
  @override
  String get splashInitializing => 'प्रारंभ किया जा रहा है...';
  @override
  String get madeWithLove => 'द्वारा बनाया गया';
  @override
  String get byNicentra => 'Nicentra';

  @override
  String get adminLoginTitle => 'श्री कृष्ण कढ़ाई';
  @override
  String get adminLoginSubtitle => 'अपने कढ़ाई साम्राज्य को संभालें';
  @override
  String get adminLoginDescription =>
      'एडमिन डैशबोर्ड एक्सेस करने के लिए साइन इन करें';
  @override
  String get adminLoginTagline =>
      'ऑपरेशन को सुव्यवस्थित करें, ऑर्डर ट्रैक करें, और हमारे शक्तिशाली एडमिन डैशबोर्ड के साथ अपने कढ़ाई व्यवसाय को बढ़ाएं।';
  @override
  String get adminLoginWelcome => 'स्वागत है एडमिन';
  @override
  String get adminEmail => 'एडमिन ईमेल';
  @override
  String get adminPassword => 'एडमिन पासवर्ड';
  @override
  String get adminPasswordHint => 'अपना पासवर्ड दर्ज करें';
  @override
  String get adminRememberMe => 'मुझे याद रखें';
  @override
  String get adminWelcomeSuccess => 'स्वागत है एडमिन!';
  @override
  String get adminForgotPassword => 'पासवर्ड भूल गए?';
  @override
  String get adminSignIn => 'साइन इन करें';
  @override
  String get adminCopyright => '© 2026 श्री कृष्ण कढ़ाई। सर्वाधिकार सुरक्षित।';

  @override
  String get enterYourEmail => 'अपना ईमेल पता दर्ज करें';
  @override
  String get resetLinkMessage =>
      'हम आपको पासवर्ड रीसेट करने के लिए एक लिंक भेजेंगे';
  @override
  String get sendResetLink => 'रीसेट लिंक भेजें';
  @override
  String get resetLinkSentMessage => 'रीसेट लिंक ईमेल पर भेजा गया';

  // ========== Design Store ==========
  @override
  String get collections => 'संग्रह';
  @override
  String get designs => 'डिज़ाइन';
  @override
  String get homeLayout => 'होम लेआउट';
  @override
  String get addSection => 'सेक्शन जोड़ें';
  @override
  String get addSectionSubtitle =>
      'होम स्क्रीन में जोड़ने के लिए एक ब्लॉक चुनें';
  @override
  String get publish => 'प्रकाशित करें';
  @override
  String get publishNow => 'अभी प्रकाशित करें';
  @override
  String get published => 'प्रकाशित';
  @override
  String get unpublishedChanges => 'अप्रकाशित बदलाव';
  @override
  String get unpublishedBannerMessage =>
      'आपके पास अप्रकाशित बदलाव हैं। प्रकाशित करने तक वे ऐप में लाइव नहीं होंगे।';
  @override
  String get addCollection => 'संग्रह जोड़ें';
  @override
  String get addDesign => 'डिज़ाइन जोड़ें';
  @override
  String get editCollection => 'संग्रह संपादित करें';
  @override
  String get editCategory => 'श्रेणी संपादित करें';
  @override
  String get editDesign => 'डिज़ाइन संपादित करें';
  @override
  String get collectionName => 'संग्रह नाम';
  @override
  String get designName => 'डिज़ाइन नाम';
  @override
  String get imageUrl => 'छवि URL';
  @override
  String get descriptionLabel => 'विवरण';
  @override
  String get positionLabel => 'स्थिति';
  @override
  String get isActiveLabel => 'सक्रिय';
  @override
  String get selectCollection => 'संग्रह चुनें';
  @override
  String get selectCategory => 'श्रेणी चुनें';
  @override
  String get code => 'कोड';
  @override
  String get authorName => 'लेखक का नाम';
  @override
  String get price => 'मूल्य';
  @override
  String get discountAmount => 'छूट राशि';
  @override
  String get isFree => 'निःशुल्क डिज़ाइन';
  @override
  String get finalPrice => 'अंतिम मूल्य';
  @override
  String get free => 'निःशुल्क';
  @override
  String get colorOrNeedleCount => 'रंग / सुई गिनती';
  @override
  String get designFormat => 'डिज़ाइन प्रारूप';
  @override
  String get stitchCount => 'टांके की संख्या';
  @override
  String get heightLabel => 'ऊंचाई (मिमी)';
  @override
  String get widthLabel => 'चौड़ाई (मिमी)';
  @override
  String get designImages => 'डिज़ाइन छवियाँ';
  @override
  String get addImageUrl => 'छवि URL जोड़ें';
  @override
  String get noCollections => 'अभी तक कोई संग्रह नहीं';
  @override
  String get noDesigns => 'अभी तक कोई डिज़ाइन नहीं';
  @override
  String get sortBy => 'क्रमबद्ध करें';
  @override
  String get sortPopularity => 'लोकप्रियता';
  @override
  String get sortNewest => 'नवीनतम';
  @override
  String get sortPriceLowHigh => 'मूल्य: कम से अधिक';
  @override
  String get sortPriceHighLow => 'मूल्य: अधिक से कम';
  @override
  String get statusLabel => 'स्थिति';

  // ---- Transactions / Orders ----
  @override
  String get orderId => 'ऑर्डर आईडी';
  @override
  String get buyer => 'खरीदार';
  @override
  String get items => 'आइटम';
  @override
  String get amount => 'राशि';
  @override
  String get allStatuses => 'सभी स्थितियाँ';
  @override
  String get statusCreated => 'बनाया गया';
  @override
  String get statusPaid => 'भुगतान किया';
  @override
  String get statusFailed => 'विफल';
  @override
  String get statusRefundInitiated => 'रिफंड शुरू';
  @override
  String get statusRefunded => 'रिफंड किया गया';
  @override
  String get paymentId => 'लेनदेन आईडी';
  @override
  String get invoice => 'चालान';
  @override
  String get timeline => 'समयरेखा';
  @override
  String get orderPlaced => 'ऑर्डर दिया गया';
  @override
  String get paidOn => 'भुगतान';
  @override
  String get refundedOn => 'रिफंड';
  @override
  String get subtotal => 'उप-योग';
  @override
  String get platformFee => 'प्लेटफ़ॉर्म शुल्क';
  @override
  String get gst => 'जीएसटी';
  @override
  String get total => 'कुल';
  @override
  String get refund => 'रिफंड';
  @override
  String get refundOrder => 'ऑर्डर रिफंड करें';
  @override
  String get refundReason => 'रिफंड का कारण';
  @override
  String get refundReasonHint => 'रिफंड का कारण';
  @override
  String get refundConfirmTitle => 'इस ऑर्डर को रिफंड करें?';
  @override
  String get refundConfirmMessage =>
      'यह भुगतान गेटवे के माध्यम से रिफंड शुरू करता है। इसे पूर्ववत नहीं किया जा सकता।';
  @override
  String get refundSuccess => 'रिफंड सफलतापूर्वक शुरू हुआ';
  @override
  String get refundFailed => 'रिफंड विफल';
  @override
  String get noTransactions => 'अभी तक कोई लेन-देन नहीं';
  @override
  String get filterByStatus => 'स्थिति के अनुसार फ़िल्टर करें';
  @override
  String get clearFilters => 'फ़िल्टर साफ़ करें';
  @override
  String get selectDateRange => 'दिनांक सीमा चुनें';

  // ---- Dashboard (live) ----
  @override
  String get totalDesigns => 'कुल डिज़ाइन';
  @override
  String get activeDesigns => 'सक्रिय डिज़ाइन';
  @override
  String get pendingDesigns => 'लंबित डिज़ाइन';
  @override
  String get totalDesigners => 'डिज़ाइनर';
  @override
  String get ordersToday => 'आज के ऑर्डर';
  @override
  String get revenueToday => 'आज की आय';
  @override
  String get revenueLast7Days => 'आय (7 दिन)';
  @override
  String get totalRevenueAllTime => 'कुल आय';
  @override
  String get revenueTrend => 'आय रुझान';
  @override
  String get last7Days => 'पिछले 7 दिन';
  @override
  String get retryLabel => 'पुनः प्रयास करें';

  // ---- Reports ----
  @override
  String get totalSales => 'कुल बिक्री';
  @override
  String get ordersCount => 'ऑर्डर';
  @override
  String get averageOrderValue => 'औसत ऑर्डर मूल्य';
  @override
  String get newUsers => 'नए उपयोगकर्ता';
  @override
  String get topDesigns => 'शीर्ष डिज़ाइन';
  @override
  String get topCategories => 'शीर्ष श्रेणियाँ';
  @override
  String get exportCsv => 'CSV निर्यात करें';
  @override
  String get exportSalesSummary => 'सारांश निर्यात करें';
  @override
  String get exportLineItems => 'लाइन आइटम निर्यात करें';
  @override
  String get unitsSold => 'इकाइयाँ';
  @override
  String get revenue => 'आय';
  @override
  String get exportSuccess => 'सफलतापूर्वक निर्यात किया गया';
  @override
  String get exportCopiedToClipboard => 'CSV क्लिपबोर्ड पर कॉपी किया गया';
  @override
  String get noReportData => 'इस अवधि के लिए कोई डेटा नहीं';

  // ---- Payouts ----
  @override
  String get designer => 'डिज़ाइनर';
  @override
  String get earningsOwed => 'देय आय';
  @override
  String get totalOwed => 'कुल देय';
  @override
  String get owed => 'देय';
  @override
  String get grossSales => 'सकल बिक्री';
  @override
  String get noEarnings => 'अभी तक कोई डिज़ाइनर आय नहीं';
  @override
  String get payoutsInterimNote =>
      'अंतरिम केवल-पढ़ने योग्य दृश्य। वास्तविक भुगतान वॉलेट मॉड्यूल के साथ आएँगे।';

  // ---- Platform Fees / Payments settings ----
  @override
  String get platformFeePercent => 'प्लेटफ़ॉर्म शुल्क (%)';
  @override
  String get gstPercent => 'जीएसटी (%)';
  @override
  String get sellerInfo => 'विक्रेता जानकारी';
  @override
  String get invoicePrefix => 'चालान उपसर्ग';
  @override
  String get sellerName => 'विक्रेता का नाम';
  @override
  String get payments => 'भुगतान';
  @override
  String get paymentMode => 'भुगतान मोड';
  @override
  String get testMode => 'टेस्ट';
  @override
  String get liveMode => 'लाइव';
  @override
  String get liveModeWarning =>
      'लाइव मोड वास्तविक भुगतान संसाधित करता है। सुनिश्चित करें कि आपकी लाइव Razorpay कुंजियाँ सही हैं।';
  @override
  String get razorpayTestKey => 'Razorpay टेस्ट कुंजी आईडी';
  @override
  String get razorpayLiveKey => 'Razorpay लाइव कुंजी आईडी';
  @override
  String get razorpayKeyHint => 'rzp_xxx (केवल Key ID — सीक्रेट की नहीं)';
  @override
  String get razorpayTestKeyHint =>
      'rzp_test_xxxxxxxx (केवल Key ID — सीक्रेट की नहीं)';
  @override
  String get razorpayLiveKeyHint =>
      'rzp_live_xxxxxxxx (केवल Key ID — सीक्रेट की नहीं)';
  @override
  String get razorpaySecretNote =>
      'सीक्रेट की एन्क्रिप्ट करके सर्वर पर सुरक्षित रूप से संग्रहीत होती है — सेव करने के बाद यह दोबारा नहीं दिखाई जाती। आप इसे कभी भी अपडेट कर सकते हैं।';
  @override
  String get razorpayTestSecretKey => 'Razorpay टेस्ट सीक्रेट की';
  @override
  String get razorpayLiveSecretKey => 'Razorpay लाइव सीक्रेट की';
  @override
  String get razorpaySecretHint => 'Key Secret पेस्ट करें';
  @override
  String get razorpaySecretSavedHint =>
      'सेव किया गया — मौजूदा रखने के लिए खाली छोड़ें';
  @override
  String get razorpaySecretSaved => 'सीक्रेट की सुरक्षित रूप से सेव हो गई';
  @override
  String get razorpayTestKeyInvalid =>
      'टेस्ट कुंजी आईडी rzp_test_ से शुरू होनी चाहिए';
  @override
  String get razorpayLiveKeyInvalid =>
      'लाइव कुंजी आईडी rzp_live_ से शुरू होनी चाहिए';
  @override
  String get razorpaySecretRequired => 'इस कुंजी आईडी का Key Secret दर्ज करें';
  @override
  String get feeValidationError => '0 और 100 के बीच मान दर्ज करें';
  @override
  String get settingsTabGeneral => 'सामान्य';
  @override
  String get settingsTabPayments => 'भुगतान';
  @override
  String get settingsTabNotifications => 'सूचनाएँ';
  @override
  String get settingsTabSeed => 'सीड';
  @override
  String get demoData => 'डेमो डेटा';
  @override
  String get notificationSettingsComingSoon => 'सूचना सेटिंग्स जल्द आ रही हैं';

  // ---- Notification settings (admin) ----
  @override
  String get notifications => 'सूचनाएं';
  @override
  String get enablePushNotifications => 'पुश सूचनाएं सक्षम करें';
  @override
  String get purchaseAlerts => 'खरीद अलर्ट';
  @override
  String get newDesignAlerts => 'उपयोगकर्ताओं को नई डिज़ाइन अलर्ट';
  @override
  String get dailySendTimes => 'दैनिक भेजने का समय (अधिकतम 4)';
  @override
  String get dailySendTimesHelp =>
      'नई-डिज़ाइन सूचनाएं हर दिन इन समयों पर उपयोगकर्ताओं को भेजी जाती हैं '
      '(अधिकतम 4)। हर समय पर, उपयोगकर्ताओं को पिछले भेजे जाने के बाद जोड़ी '
      'गई डिज़ाइनों का सारांश मिलता है। समय IST (Asia/Kolkata) में हैं।';
  @override
  String get addSendTime => 'समय जोड़ें';
  @override
  String get maxFourSlots => 'आप प्रतिदिन 4 समय तक सेट कर सकते हैं।';

  // ---- Unsaved-changes guard (admin settings) ----
  @override
  String get unsavedChanges => 'आपके परिवर्तन सहेजे नहीं गए हैं';
  @override
  String get discardChanges => 'असहेजे परिवर्तन छोड़ें?';
  @override
  String get discardChangesBody =>
      'सूचना सेटिंग्स में आपके परिवर्तन सहेजे नहीं गए हैं। इन्हें छोड़कर '
      'टैब बदलें?';
  @override
  String get discard => 'छोड़ें';
  @override
  String get keepEditing => 'संपादन जारी रखें';

  // ---- Broadcast (admin) ----
  @override
  String get sendBroadcast => 'ब्रॉडकास्ट भेजें';
  @override
  String get broadcastTitle => 'शीर्षक';
  @override
  String get broadcastBody => 'संदेश';
  @override
  String get sendToAllUsers => 'सभी उपयोगकर्ताओं को भेजें';
  @override
  String get broadcastSent => 'सभी उपयोगकर्ताओं को सूचना भेजी गई';
  @override
  String broadcastSentCount(int count) =>
      '$count उपयोगकर्ता(ओं) को सूचना भेजी गई';
  @override
  String get broadcastConfirmMessage =>
      'यह सभी उपयोगकर्ताओं को पुश सूचना भेजेगा। जारी रखें?';
  @override
  String get confirmBroadcastTitle => 'सभी उपयोगकर्ताओं को भेजें?';
  @override
  String get confirmBroadcastBody =>
      'यह सूचना हर उपयोगकर्ता को भेजी जाएगी। इसे पूर्ववत नहीं किया जा सकता।';
  @override
  String get send => 'भेजें';
  @override
  String get broadcastTitleRequired => 'शीर्षक आवश्यक है';
  @override
  String get broadcastTitleTooLong => 'शीर्षक अधिकतम 120 अक्षर का हो सकता है';
  @override
  String get broadcastBodyRequired => 'संदेश आवश्यक है';
  @override
  String get broadcastComposeHeading => 'सभी उपयोगकर्ताओं को सूचना भेजें';
  @override
  String get suggestedTemplates => 'सुझाव';
  @override
  String get tplNewCollectionTitle => 'नया कलेक्शन आ गया 🎉';
  @override
  String get tplNewCollectionBody =>
      'नई एम्ब्रॉयडरी डिज़ाइन उपलब्ध हैं — नवीनतम कलेक्शन देखें।';
  @override
  String get tplSaleTitle => 'सीमित समय का ऑफर 🔥';
  @override
  String get tplSaleBody =>
      'चुनिंदा डिज़ाइनों पर खास छूट। खत्म होने से पहले पाएं!';
  @override
  String get tplFestivalTitle => 'त्योहार विशेष ✨';
  @override
  String get tplFestivalBody =>
      'हमारी त्योहारी एम्ब्रॉयडरी डिज़ाइनों के साथ जश्न मनाएं — नए विकल्प जोड़े गए।';
  @override
  String get tplRestockTitle => 'फिर से उपलब्ध 📦';
  @override
  String get tplRestockBody => 'लोकप्रिय डिज़ाइन फिर से उपलब्ध हैं। अभी पाएं।';
  @override
  String get tplFreeDesignTitle => 'मुफ्त डिज़ाइन उपलब्ध 🎁';
  @override
  String get tplFreeDesignBody =>
      'एक नई मुफ्त डिज़ाइन उपलब्ध है — आज ही डाउनलोड करें।';

  // ---- Admin notification inbox ----
  @override
  String get markAllRead => 'सभी पढ़ी हुई चिह्नित करें';
  @override
  String get noAdminNotifications => 'अभी कोई सूचना नहीं';
  @override
  String get adminNotificationsTitle => 'सूचनाएं';
  @override
  String get viewMore => 'और देखें';

  // ---- Design form ----
  @override
  String get basicDetails => 'मूल जानकारी';
  @override
  String get collectionAndStatus => 'संग्रह और स्थिति';
  @override
  String get pricingSection => 'मूल्य';
  @override
  String get designSpecifications => 'डिज़ाइन विवरण';
  @override
  String get designFilesHelp =>
      'अपने फ़ॉर्मेट चुनें, फिर जितनी चाहें उतनी फ़ाइलें जोड़ें। खरीदार सभी फ़ाइलें एक साथ डाउनलोड करते हैं।';
  @override
  String get addDesignFiles => 'फ़ाइलें जोड़ें';
  @override
  String filesCount(int count) => '$count फ़ाइलें';
  @override
  String removeFormatMessage(String format, int count) =>
      'इससे इस डिज़ाइन से $format की ${filesCount(count)} हट जाएँगी।';
  @override
  String get designNameHint => 'जैसे: ज़रखान टॉप';
  @override
  String get designCodeAuto => 'सेव करने पर अपने आप बनेगा';
  @override
  String get needleCountHint => 'जैसे: 9 नीडल';
  @override
  String get descriptionHint => 'खरीदारों के लिए डिज़ाइन का विवरण लिखें';
  @override
  String get priceRequired => 'मूल्य दर्ज करें या मुफ़्त डिज़ाइन चालू करें';
  @override
  String get wholeNumberOnly => 'पूर्ण संख्या दर्ज करें';
  @override
  String get discountTooHigh => 'मूल्य से कम होना चाहिए';
  @override
  String get checkHighlightedFields => 'कृपया हाइलाइट किए गए फ़ील्ड जाँचें';
  @override
  String get designFileRequired => 'कम से कम एक डिज़ाइन फ़ाइल जोड़ें';
  @override
  String formatNeedsFile(String formats) =>
      '$formats के लिए फ़ाइल जोड़ें, या वह फ़ॉर्मेट बंद करें';
  @override
  String get media => 'मीडिया';
  @override
  String get images => 'इमेज';
  @override
  String get listView => 'सूची दृश्य';
  @override
  String get gridView => 'ग्रिड दृश्य';
  @override
  String get coverImage => 'कवर';
  @override
  String get reorderImagesHint =>
      'क्रम बदलने के लिए इमेज को दूसरी इमेज पर खींचें (फ़ोन पर पहले दबाकर रखें)। पहली इमेज कवर होती है।';
  @override
  String get searchMediaHint => 'डिज़ाइन कोड या फ़ाइल नाम';
  @override
  String get notUsed => 'उपयोग में नहीं';
  @override
  String get usedIn => 'यहाँ उपयोग में';
  @override
  String get noMediaFound => 'कुछ नहीं मिला';
  @override
  String get downloadSaved => 'फ़ाइल डाउनलोड हो गई';
  @override
  String get downloadFailed =>
      'फ़ाइल डाउनलोड नहीं हो सकी। कृपया फिर कोशिश करें।';
  @override
  String get cannotDeleteMedia => 'यह इमेज उपयोग में है';
  @override
  String get deletePermanentMessage =>
      'फ़ाइल हमेशा के लिए हट जाएगी और इसे वापस नहीं लाया जा सकता।';
  @override
  String get mediaUsesChanged =>
      'इस फ़ाइल का उपयोग अभी बदला है, इसलिए कुछ भी नहीं हटाया गया। कृपया जाँचकर फिर कोशिश करें।';
  @override
  String get designZoom => 'डिज़ाइन ज़ूम';
  @override
  String get zoomBeforePurchase => 'खरीदने से पहले ज़ूम की अनुमति दें';
  @override
  String get zoomBeforePurchaseHint =>
      'चालू होने पर ऐप में सभी लोग डिज़ाइन की इमेज ज़ूम कर सकते हैं। बंद होने पर केवल वही ज़ूम कर सकते हैं जिन्होंने डिज़ाइन खरीदा है।';
  @override
  String mediaUsedElsewhere(String places) =>
      'पहले इन जगहों पर इमेज बदलें, फिर इसे हटाएँ:\n\n$places';
  @override
  String deleteUsedImageMessage(String codes) =>
      'यह इन डिज़ाइनों से भी हट जाएगी: $codes';
  @override
  String deleteUsedFileMessage(String codes) =>
      'यह इन डिज़ाइनों से भी हट जाएगी: $codes। जिन ग्राहकों ने इन्हें खरीदा है, वे यह फ़ाइल डाउनलोड नहीं कर पाएँगे।';
  @override
  String get refundId => 'रिफंड आईडी';
  @override
  String get copy => 'कॉपी करें';
  @override
  String get copied => 'कॉपी हो गया';
  @override
  String get notPaidYet => 'अभी भुगतान नहीं हुआ';
  @override
  String get paymentFailedNote => 'भुगतान विफल रहा';
  @override
  String get freeOrderNote => 'निःशुल्क ऑर्डर';
  @override
  String get demoOrderNote => 'डेमो ऑर्डर के लिए नहीं';
  @override
  String get notRecorded => 'दर्ज नहीं है';

  // ========== AI help in Add Design ==========
  @override
  String get generateWithAi => 'AI से बनाएं';
  @override
  String get generateWithAiHint =>
      'इस डिज़ाइन को पहने मॉडल की कवर फ़ोटो बनाएं, या EMB फ़ाइल से विवरण भरें।';
  @override
  String get aiFromPhoto => 'फ़ोटो से';
  @override
  String get aiFromEmb => 'EMB फ़ाइल से';
  @override
  String get aiDesignPhoto => 'डिज़ाइन फ़ोटो';
  @override
  String get aiDesignPhotoOptional => 'डिज़ाइन फ़ोटो (वैकल्पिक)';
  @override
  String get aiPhotoHelp => 'कढ़ाई की साफ़ और सीधी फ़ोटो इस्तेमाल करें।';
  @override
  String get aiEmbPhotoHelp =>
      'फ़ाइल के अंदर की छोटी तस्वीर से बेहतर नतीजा साफ़ फ़ोटो से मिलता है।';
  @override
  String get aiEmbFile => 'EMB फ़ाइल';
  @override
  String get aiChooseEmb => 'EMB फ़ाइल चुनें';
  @override
  String get aiOnlyEmb => 'EMB फ़ाइल चुनें। DST और DHE अभी समर्थित नहीं हैं।';
  @override
  String get aiStoredPhotosOnly =>
      'फ़ोटो अपलोड करें या लाइब्रेरी से चुनें। वेबसाइट लिंक यहां काम नहीं करते।';
  @override
  String get aiGarment => 'परिधान';
  @override
  String get garmentSaree => 'साड़ी';
  @override
  String get garmentKurti => 'कुर्ती';
  @override
  String get garmentLehenga => 'लहंगा';
  @override
  String get garmentBlouse => 'ब्लाउज़';
  @override
  String get garmentGown => 'गाउन';
  @override
  String get aiNotes => 'अतिरिक्त निर्देश (वैकल्पिक)';
  @override
  String get aiNotesHint => 'जैसे लाल सिल्क, महल की पृष्ठभूमि';
  @override
  String get aiGenerate => 'बनाएं';
  @override
  String get aiTryAgain => 'फिर से बनाएं';
  @override
  String get aiUseThis => 'इसे इस्तेमाल करें';
  @override
  String get aiReading => 'फ़ाइल पढ़ी जा रही है…';
  @override
  String get aiDrawing => 'फ़ोटो बनाई जा रही है…';
  @override
  String get aiCheckPhoto =>
      'AI कढ़ाई के छोटे विवरण बदल सकता है। इस्तेमाल से पहले असली डिज़ाइन से मिलाएं।';
  @override
  String get aiUseAsCover => 'इस फ़ोटो को कवर छवि बनाएं';
  @override
  String get aiNeedsPhoto =>
      'इस फ़ाइल के अंदर की तस्वीर बहुत छोटी है। मॉडल फ़ोटो बनाने के लिए डिज़ाइन फ़ोटो जोड़ें।';
  @override
  String get aiFileDetails => 'फ़ाइल से विवरण';
  @override
  String get aiSize => 'आकार (ऊंचाई × चौड़ाई)';
  @override
  String get aiThreadColors => 'धागे के रंग';
  @override
  String get aiFilledForm => 'फ़ॉर्म में जोड़ा गया। जांचें, फिर सेव करें।';
  @override
  String get viewLarger => 'बड़ा करके देखें';
  @override
  String get zoomIn => 'ज़ूम इन';
  @override
  String get zoomOut => 'ज़ूम आउट';
  @override
  String get aiModelPhoto => 'मॉडल फ़ोटो';
  @override
  String get garmentTypes => 'परिधान के प्रकार';
  @override
  String get manageGarments => 'जोड़ें या बदलें';
  @override
  String get addGarment => 'परिधान जोड़ें';
  @override
  String get editGarment => 'परिधान बदलें';
  @override
  String get garmentName => 'परिधान का नाम';
  @override
  String get garmentNameHint => 'जैसे अनारकली सूट';
  @override
  String get garmentDetails => 'कैसा दिखता है (वैकल्पिक)';
  @override
  String get garmentDetailsHint => 'जैसे ज़मीन तक लंबा, घेरदार, पूरी आस्तीन';
  @override
  String get garmentNameTaken => 'यह परिधान पहले से सूची में है।';
  @override
  String get garmentSaved => 'परिधान सेव हो गया';
  @override
  String garmentTooLong(int name, int details) =>
      'नाम $name और विवरण $details अक्षरों से कम रखें।';
  @override
  String deleteGarmentMessage(String name) =>
      '"$name" को सूची से हटाएं? पहले बनी फ़ोटो वैसी ही रहेंगी।';
}
