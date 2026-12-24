/// Abstract base class for all locale implementations
/// Every locale must implement these getters to provide translated strings
abstract class LocaleStrings {
  // ========== App General ==========
  String get appName;
  String get appVersion;
  String get appTagline;

  // ========== Common ==========
  String get confirm;
  String get cancel;
  String get ok;
  String get dismiss;
  String get back;
  String get next;
  String get skip;
  String get done;
  String get delete;
  String get edit;
  String get save;
  String get retry;
  String get refresh;
  String get loading;
  String get error;
  String get success;
  String get warning;
  String get info;
  String get close;

  // ========== Splash Screen ==========
  String get splashTitle;
  String get splashWelcomeTo;
  String get splashTagline;
  String get splashInitializing;
  String get madeWithLove;
  String get byNicentra;

  // ========== Walkthrough Screens ==========
  String get walkthroughSkip;
  String get walkthroughGetStarted;
  String get walkthroughNext;

  // Discover Page
  String get discoverTitle;
  String get discoverSubtitle;
  String get discoverFeature1Title;
  String get discoverFeature1Desc;
  String get discoverFeature2Title;
  String get discoverFeature2Desc;
  String get discoverFeature3Title;
  String get discoverFeature3Desc;

  // Collaborate Page
  String get collaborateTitle;
  String get collaborateSubtitle;
  String get collaborateFeature1Title;
  String get collaborateFeature1Desc;
  String get collaborateFeature2Title;
  String get collaborateFeature2Desc;
  String get collaborateFeature3Title;
  String get collaborateFeature3Desc;

  // Get Started Page
  String get getStartedTitle;
  String get getStartedSubtitle;
  String get getStartedSignUp;
  String get getStartedSignIn;

  // ========== Authentication ==========
  String get email;
  String get password;
  String get confirmPassword;
  String get forgotPassword;
  String get signIn;
  String get signUp;
  String get signOut;
  String get loginTitle;
  String get loginSubtitle;
  String get registerTitle;
  String get registerSubtitle;
  String get noAccount;
  String get haveAccount;
  String get rememberMe;

  // ========== Validation Errors ==========
  String get fieldRequired;
  String get invalidEmail;
  String get invalidPhone;
  String get passwordTooShort;
  String get passwordNoNumber;
  String get passwordsDoNotMatch;

  // ========== Notifications & Messages ==========
  String get noInternetConnection;
  String get serverError;
  String get unknownError;
  String get tryAgain;
  String get noData;
  String get noResults;
  String get emptyList;

  // ========== Dialog Messages ==========
  String get confirmDelete;
  String get deleteConfirmation;
  String get deleteSuccess;
  String get deleteError;

  // ========== Home Screen ==========
  String get home;
  String get search;
  String get cart;
  String get wishlist;
  String get favorites;
  String get noFavoritesYet;
  String get noFavoritesHint;
  String get profile;
  String get menu;
  String get settings;

  // ========== Products ==========
  String get products;
  String get productDetails;
  String get addToCart;
  String get buyNow;
  String get price;
  String get quantity;
  String get inStock;
  String get outOfStock;
  String get description;
  String get reviews;
  String get rating;

  // ========== Orders ==========
  String get orders;
  String get orderHistory;
  String get orderDetails;
  String get orderStatus;
  String get orderDate;
  String get orderTotal;
  String get trackOrder;
  String get orderPending;
  String get orderProcessing;
  String get orderShipped;
  String get orderDelivered;
  String get orderCancelled;

  // ========== Cart ==========
  String get cartEmpty;
  String get cartContinueShopping;
  String get subtotal;
  String get shipping;
  String get tax;
  String get total;
  String get checkout;
  String get removeFromCart;

  // ========== User Profile ==========
  String get myProfile;
  String get editProfile;
  String get myAddresses;
  String get paymentMethods;
  String get preferences;
  String get language;
  String get darkMode;
  String get lightMode;
  String get appearance;
  String get systemDefault;
  String get languageEnglish;
  String get languageHindi;
  String get languageChanged;
  String get notifications;
  String get aboutUs;
  String get contactUs;
  String get privacyPolicy;
  String get termsOfService;
  String get logout;
  String get logoutConfirmMessage;
  String get accountSuspendedMessage;

  // ========== Form Placeholders ==========
  String get enterEmail;
  String get enterPassword;
  String get enterName;
  String get enterPhone;
  String get searchProducts;
  String get enterSearchQuery;

  // ========== Image Picker ==========
  String get chooseFromGallery;
  String get takePhoto;
  String get camera;
  String get gallery;

  // ========== Custom Orders ==========
  String get customOrder;
  String get customOrderTitle;
  String get uploadImage;
  String get selectDesign;
  String get chooseColors;
  String get estimatedPrice;
  String get submitOrder;

  // ========== Work & Projects ==========
  String get myWorkDashboard;
  String get myOrders;
  String get myPurchases;
  String get pressBackAgainToExit;
  String get all;
  String get open;
  String get inProgress;
  String get completed;
  String get noProjectsFound;
  String get noOrdersFound;

  // ========== Home Screen Sections ==========
  String get newArrival2024;
  String get royalZardosiCollection;
  String get explore;
  String get authorizedSellers;
  String get verifiedArtisansStudios;
  String get viewAll;
  String get verified;
  String get free;
  String get designs;
  String get code;
  String get authorName;
  String get colorOrNeedleCount;
  String get designFormat;
  String get designFiles;
  String get download;
  String get purchaseToDownload;
  String get stitchCount;
  String get heightLabel;
  String get widthLabel;
  String get trendingDesigns;
  String get sareeDesigns;
  String get exploreCollections;
  String get categories;
  String get recentlyViewed;

  // ========== Profile Screen ==========
  String get wallet;
  String get availableBalance;
  String get addFunds;
  String get goldPlan;
  String get membershipExpires;
  String get studioManagement;
  String get myWork;
  String get mySellingProducts;
  String get switchToDesigner;
  String get support;
  String get whatsappSupport;
  String get termsConditions;

  // ========== Cart / Checkout / Purchases (Phase 2) ==========
  String get myCart;
  String get inCart;
  String get viewCart;
  String get goToCart;
  String get cartEmptyMessage;
  String get browseDesigns;
  String get proceedToCheckout;
  String get checkoutTitle;
  String get orderSummary;
  String get platformFee;
  String get gst;
  String get grandTotal;
  String get payNow;
  String get buyerEmail;
  String get buyerEmailHint;
  String get paymentSuccessful;
  String get paymentSuccessMessage;
  String get paymentCancelled;
  String get paymentFailed;
  String get paymentPending;
  String get paymentPriceChanged;
  String get paymentAlreadyOwned;
  String get paymentItemsUnavailable;
  String get paymentNotConfigured;
  String get getForFree;
  String get owned;
  String get purchaseToDownloadCta;
  String get noPurchasesYet;
  String get noPurchasesMessage;
  String get purchasedOn;
  String get suggestedForYou;
  String get suggestedForYouSubtitle;
  String get designDescription;
  String get designInformation;
  String get moreInThisCategory;
  String get moreInThisCategorySubtitle;
  String get exploreCategories;
  String get exploreCategoriesSubtitle;
  String get itemRemovedFromCart;
  String get addedToCart;
  String get cartLimitReached;
  String get viewMyPurchases;

  // ========== Notifications ==========
  // Note: `notifications` (screen/menu title) already declared above under Settings.
  String get noNotifications;
  String get markAllRead;
  String get deleteNotification;
  String get notificationDeleted;
  String get notificationsEmptyHint;
  String get timestampJustNow;
  String timeAgoMinutes(int minutes);
  String timeAgoHours(int hours);
  String timeAgoDays(int days);

  // ========== Search & Filters (WS-B1) ==========
  String get filters;
  String get priceRange;
  String get minPrice;
  String get maxPrice;
  String get freeOnly;
  String get applyFilters;
  String get clearFilters;
  String get sortBy;
  String get sortNewest;
  String get sortPopular;
  String get sortPriceLowHigh;
  String get sortPriceHighLow;
  String get allCategories;
  String get searchStartTyping;

  // ========== Reviews (WS-B2) ==========
  String get writeReview;
  String get editReview;
  String get deleteReview;
  String get deleteReviewConfirm;
  String get yourRating;
  String get reviewHint;
  String get submitReview;
  String get reviewSubmitted;
  String get reviewDeleted;
  String get noReviewsYet;
  String get purchaseToReview;
  String get showLess;
  String reviewsCount(int count);

  // ========== Orders & Invoice (WS-B3) ==========
  String get designsTab;
  String get invoice;
  String get downloadInvoice;
  String get invoiceFailed;
  String get invoiceNumber;
  String get orderId;
  String get transactionId;
  String get orderItems;
  String get orderStatusPaid;
  String get orderStatusPending;
  String get orderStatusFailed;
  String get orderStatusRefunded;
  String get orderStatusRefundInitiated;

  // ========== Notification Preferences (WS-B4) ==========
  String get notificationPreferences;
  String get pushNotifications;
  String get pushNotificationsDesc;
  String get purchaseAlerts;
  String get purchaseAlertsDesc;
  String get newDesignAlerts;
  String get newDesignAlertsDesc;
  String get promotionalNotifications;
  String get promotionalNotificationsDesc;
  String get preferencesSaved;

  // ========== Generic feedback (D6) ==========
  String get somethingWentWrong;

  // ========== Support, consent & account deletion ==========
  String get contactUsMessage;
  String get emailSupport;
  String get account;
  String get deleteAccount;
  String get deleteAccountMessage;
  String get accountDeleted;
  String get consentPrefix;
  String get consentAnd;
  String get consentSuffix;
  String get aboutUsMessage;
  String get businessNameLabel;
  String get businessAddressLabel;

  // ---- Design downloads ----
  String downloadAllFiles(int count);
  String downloadingFile(int current, int total, int percent);
  String downloadingDesign(String name);
  String get downloadComplete;
  String downloadCompleteBody(String name);
  String downloadSavedTo(String folder);
  String get openFolder;
  String get downloadFailed;
  String get downloadSaveFailed;
  String get downloadAlreadyRunning;
  String get downloadsChannel;
  String get downloadNotOwned;
  String get downloadContinuesHint;
  String get downloadKeepAppOpen;
}
