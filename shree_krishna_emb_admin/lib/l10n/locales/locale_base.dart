/// Abstract base class for all admin locale implementations
/// Every locale must implement these getters to provide translated strings
abstract class LocaleStrings {
  // ========== App General ==========
  String get appName;
  String get appVersion;

  // ========== Common ==========
  String get confirm;
  String get cancel;
  String get ok;
  String get dismiss;
  String get back;
  String get next;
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
  String get add;
  String get create;
  String get update;
  String get view;
  String get export;
  String get import_;
  String get search;
  String get filter;
  String get sort;
  String get settings;

  // ========== Dashboard ==========
  String get dashboard;
  String get adminDashboard;
  String get dashboardWelcome;
  String get totalOrders;
  String get totalRevenue;
  String get totalUsers;
  String get totalProducts;
  String get recentOrders;
  String get recentActivity;
  String get newDesign;
  String get by;
  String get justNow;
  String minutesAgo(int minutes);
  String hoursAgo(int hours);
  String daysAgo(int days);
  String get analytics;
  String get statistics;

  // ========== Products Management ==========
  String get products;
  String get manageProducts;
  String get addProduct;
  String get editProduct;
  String get productName;
  String get productDescription;
  String get productPrice;
  String get productCategory;
  String get productStock;
  String get productImage;
  String get productStatus;
  String get active;
  String get inactive;
  String get allLabel;
  String get perPage;
  String get mediaLibrary;
  String get uploadImages;
  String get uploading;

  /// Single-file upload progress, e.g. "Uploading 42%".
  String uploadingPercent(int percent);

  /// Batch upload progress, e.g. "Uploading 2/5 · 42%".
  String uploadingBatch(int done, int total, int percent);
  String get dragDropHint;
  String get useImage;
  String get chooseFromLibrary;
  String get addImage;
  String get changeImage;
  String get uploadFromDevice;
  String get selectFromDevice;
  String get selected;
  // Design source files + Design File Library
  String get designFiles;
  String get designFileLibrary;
  String get uploadDesignFiles;
  String get addDesignFile;
  String get useFile;
  String get alsoDeleteCategoriesDesigns;
  String get alsoDeleteDesigns;
  String get deleteCollectionOnlyNote;
  String get deleteCollectionCascadeNote;
  String get deleteCategoryOnlyNote;
  String get deleteCategoryCascadeNote;
  String get deleteImpactTitle;
  String get noProducts;
  String get productAdded;
  String get productUpdated;
  String get productDeleted;

  // ========== Orders Management ==========
  String get orders;
  String get manageOrders;
  String get orderID;
  String get orderDate;
  String get orderStatus;
  String get orderTotal;
  String get orderCustomer;
  String get orderDetails;
  String get orderItems;
  String get shippingAddress;
  String get billingAddress;
  String get paymentMethod;
  String get trackingNumber;
  String get pending;
  String get processing;
  String get shipped;
  String get delivered;
  String get cancelled;
  String get returned;
  String get noOrders;
  String get orderUpdated;

  // ========== Users Management ==========
  String get users;
  String get manageUsers;
  String get userName;
  String get userEmail;
  String get userPhone;
  String get userStatus;
  String get userJoinDate;
  String get userOrders;
  String get userDetails;
  String get blockUser;
  String get unblockUser;
  String get noUsers;

  // ========== Categories ==========
  String get categories;
  String get manageCategories;
  String get addCategory;
  String get categoryName;
  String get categoryDescription;
  String get categoryImage;
  String get noCategories;
  String get categoryAdded;
  String get categoryUpdated;
  String get categoryDeleted;

  // ========== Theme Configuration ==========
  String get themeConfiguration;
  String get manageTheme;
  String get primaryColor;
  String get secondaryColor;
  String get accentColor;
  String get fontFamily;
  String get borderRadius;
  String get spacing;
  String get darkMode;
  String get lightMode;
  String get themeUpdated;
  String get previewChanges;
  String get applyChanges;

  // ========== Analytics & Reports ==========
  String get reports;
  String get generateReport;
  String get salesReport;
  String get userReport;
  String get inventoryReport;
  String get dateRange;
  String get from;
  String get to;
  String get download;
  String get noData;

  // ========== Settings Screen ==========
  String get appearance;
  String get systemDefault;
  String get languageEnglish;
  String get languageHindi;
  String get languageChanged;

  // ========== Dashboard Shell (sidebar / app bar) ==========
  String get adminPanel;
  String get approvalQueue;
  String get designStore;
  String get userManagement;
  String get transactions;
  String get platformFees;
  String get payouts;
  String get support;
  String get searchPlaceholder;
  String get insightsTitle;
  String get approvedDesigns;

  // ========== Settings ==========
  String get appSettings;
  String get generalSettings;
  String get securitySettings;
  String get notificationSettings;
  String get emailNotifications;
  String get pushNotifications;
  String get currency;
  String get timezone;
  String get language;
  String get settingsSaved;

  // ========== Validation & Errors ==========
  String get fieldRequired;
  String get invalidEmail;
  String get invalidPhone;
  String get invalidPrice;
  String get invalidQuantity;
  String get serverError;
  String get unknownError;
  String get networkError;

  // ========== Confirmation Dialogs ==========
  String get confirmDelete;
  String get confirmDeleteMessage;
  String get deleteSuccess;
  String get deleteError;

  // ========== Admin Actions ==========
  String get logout;
  String get logoutConfirmTitle;
  String get logoutConfirmMessage;
  String get login;
  String get email;
  String get password;
  String get forgotPassword;
  String get resetPassword;
  String get changePassword;
  String get profile;
  String get editProfile;
  String get aboutUs;
  String get contactSupport;
  String get help;
  String get documentation;

  // ========== Splash Screen ==========
  String get splashTitle;
  String get splashWelcomeTo;
  String get splashTagline;
  String get splashInitializing;
  String get madeWithLove;
  String get byNicentra;

  // ========== Admin Login Screen ==========
  String get adminLoginTitle;
  String get adminLoginSubtitle;
  String get adminLoginDescription;
  String get adminLoginTagline;
  String get adminLoginWelcome;
  String get adminEmail;
  String get adminPassword;
  String get adminPasswordHint;
  String get adminRememberMe;
  String get adminForgotPassword;
  String get adminSignIn;
  String get adminWelcomeSuccess;
  String get adminCopyright;

  // ========== Forgot Password Screen ==========
  String get enterYourEmail;
  String get resetLinkMessage;
  String get sendResetLink;
  String get resetLinkSentMessage;

  // ========== Design Store ==========
  String get collections;
  String get designs;
  String get homeLayout;
  String get addSection;
  String get addSectionSubtitle;
  String get publish;
  String get publishNow;
  String get published;
  String get unpublishedChanges;
  String get unpublishedBannerMessage;
  String get addCollection;
  String get addDesign;
  String get editCollection;
  String get editCategory;
  String get editDesign;
  String get collectionName;
  String get designName;
  String get imageUrl;
  String get descriptionLabel;
  String get positionLabel;
  String get isActiveLabel;
  String get selectCollection;
  String get selectCategory;
  String get code;
  String get authorName;
  String get price;
  String get discountAmount;
  String get isFree;
  String get finalPrice;
  String get free;
  String get colorOrNeedleCount;
  String get designFormat;
  String get stitchCount;
  String get heightLabel;
  String get widthLabel;
  String get designImages;
  String get addImageUrl;
  String get noCollections;
  String get noDesigns;
  String get sortBy;
  String get sortPopularity;
  String get sortNewest;
  String get sortPriceLowHigh;
  String get sortPriceHighLow;
  String get statusLabel;

  // ---- Transactions / Orders ----
  String get orderId;
  String get buyer;
  String get items;
  String get amount;
  String get allStatuses;
  String get statusCreated;
  String get statusPaid;
  String get statusFailed;
  String get statusRefundInitiated;
  String get statusRefunded;
  String get paymentId;
  String get invoice;
  String get timeline;
  String get orderPlaced;
  String get paidOn;
  String get refundedOn;
  String get subtotal;
  String get platformFee;
  String get gst;
  String get total;
  String get refund;
  String get refundOrder;
  String get refundReason;
  String get refundReasonHint;
  String get refundConfirmTitle;
  String get refundConfirmMessage;
  String get refundSuccess;
  String get refundFailed;
  String get noTransactions;
  String get filterByStatus;
  String get clearFilters;
  String get selectDateRange;

  // ---- Dashboard (live) ----
  String get totalDesigns;
  String get activeDesigns;
  String get pendingDesigns;
  String get totalDesigners;
  String get ordersToday;
  String get revenueToday;
  String get revenueLast7Days;
  String get totalRevenueAllTime;
  String get revenueTrend;
  String get last7Days;
  String get retryLabel;

  // ---- Reports ----
  String get totalSales;
  String get ordersCount;
  String get averageOrderValue;
  String get newUsers;
  String get topDesigns;
  String get topCategories;
  String get exportCsv;
  String get exportSalesSummary;
  String get exportLineItems;
  String get unitsSold;
  String get revenue;
  String get exportSuccess;
  String get exportCopiedToClipboard;
  String get noReportData;

  // ---- Payouts ----
  String get designer;
  String get earningsOwed;
  String get totalOwed;
  String get owed;
  String get grossSales;
  String get noEarnings;
  String get payoutsInterimNote;

  // ---- Platform Fees / Payments settings ----
  String get platformFeePercent;
  String get gstPercent;
  String get sellerInfo;
  String get invoicePrefix;
  String get sellerName;
  String get payments;
  String get paymentMode;
  String get testMode;
  String get liveMode;
  String get liveModeWarning;
  String get razorpayTestKey;
  String get razorpayLiveKey;
  String get razorpayKeyHint;
  String get razorpayTestKeyHint;
  String get razorpayLiveKeyHint;
  String get razorpaySecretNote;
  String get razorpayTestSecretKey;
  String get razorpayLiveSecretKey;
  String get razorpaySecretHint;
  String get razorpaySecretSavedHint;
  String get razorpaySecretSaved;
  String get razorpayTestKeyInvalid;
  String get razorpayLiveKeyInvalid;
  String get razorpaySecretRequired;
  String get feeValidationError;
  // Settings tabs
  String get settingsTabGeneral;
  String get settingsTabPayments;
  String get settingsTabNotifications;
  String get settingsTabSeed;
  String get demoData;
  String get notificationSettingsComingSoon;

  // ---- Notification settings (admin) ----
  String get notifications;
  String get enablePushNotifications;
  String get purchaseAlerts;
  String get newDesignAlerts;
  String get dailySendTimes;
  String get dailySendTimesHelp;
  String get addSendTime;
  String get maxFourSlots;

  // ---- Unsaved-changes guard (admin settings) ----
  String get unsavedChanges;
  String get discardChanges;
  String get discardChangesBody;
  String get discard;
  String get keepEditing;

  // ---- Broadcast (admin) ----
  String get sendBroadcast;
  String get broadcastTitle;
  String get broadcastBody;
  String get sendToAllUsers;
  String get broadcastSent;
  String broadcastSentCount(int count);
  String get broadcastConfirmMessage;
  String get confirmBroadcastTitle;
  String get confirmBroadcastBody;
  String get send;
  String get broadcastTitleRequired;
  String get broadcastTitleTooLong;
  String get broadcastBodyRequired;
  String get broadcastComposeHeading;
  String get suggestedTemplates;
  String get tplNewCollectionTitle;
  String get tplNewCollectionBody;
  String get tplSaleTitle;
  String get tplSaleBody;
  String get tplFestivalTitle;
  String get tplFestivalBody;
  String get tplRestockTitle;
  String get tplRestockBody;
  String get tplFreeDesignTitle;
  String get tplFreeDesignBody;

  // ---- Admin notification inbox ----
  String get markAllRead;
  String get noAdminNotifications;
  String get adminNotificationsTitle;
  String get viewMore;

  // ---- Design form ----
  String get basicDetails;
  String get collectionAndStatus;
  String get pricingSection;
  String get designSpecifications;
  String get designFilesHelp;
  String get addDesignFiles;
  String filesCount(int count);
  String removeFormatMessage(String format, int count);
  String get designNameHint;
  String get designCodeAuto;
  String get needleCountHint;
  String get descriptionHint;
  String get priceRequired;
  String get wholeNumberOnly;
  String get discountTooHigh;
  String get checkHighlightedFields;
  String get designFileRequired;
  String formatNeedsFile(String formats);
  String get media;
  String get images;
  String get listView;
  String get gridView;
  String get coverImage;
  String get reorderImagesHint;
  String get searchMediaHint;
  String get notUsed;
  String get usedIn;
  String get noMediaFound;
  String get downloadSaved;
  String get downloadFailed;
  String get cannotDeleteMedia;
  String get deletePermanentMessage;
  String get mediaUsesChanged;
  String get designZoom;
  String get zoomBeforePurchase;
  String get zoomBeforePurchaseHint;
  String mediaUsedElsewhere(String places);
  String deleteUsedImageMessage(String codes);
  String deleteUsedFileMessage(String codes);
  String get refundId;
  String get copy;
  String get copied;
  String get notPaidYet;
  String get paymentFailedNote;
  String get freeOrderNote;
  String get demoOrderNote;
  String get notRecorded;

  // ========== AI help in Add Design ==========
  String get generateWithAi;
  String get generateWithAiHint;
  String get aiFromPhoto;
  String get aiFromEmb;
  String get aiDesignPhoto;
  String get aiDesignPhotoOptional;
  String get aiPhotoHelp;
  String get aiEmbPhotoHelp;
  String get aiEmbFile;
  String get aiChooseEmb;
  String get aiOnlyEmb;
  String get aiStoredPhotosOnly;
  String get aiGarment;
  String get garmentSaree;
  String get garmentKurti;
  String get garmentLehenga;
  String get garmentBlouse;
  String get garmentGown;
  String get aiNotes;
  String get aiNotesHint;
  String get aiGenerate;
  String get aiTryAgain;
  String get aiUseThis;
  String get aiReading;
  String get aiDrawing;
  String get aiCheckPhoto;
  String get aiUseAsCover;
  String get aiNeedsPhoto;
  String get aiFileDetails;
  String get aiSize;
  String get aiThreadColors;
  String get aiFilledForm;
  String get viewLarger;
  String get zoomIn;
  String get zoomOut;
  String get aiModelPhoto;
  String get garmentTypes;
  String get manageGarments;
  String get addGarment;
  String get editGarment;
  String get garmentName;
  String get garmentNameHint;
  String get garmentDetails;
  String get garmentDetailsHint;
  String get garmentNameTaken;
  String get garmentSaved;
  String garmentTooLong(int name, int details);
  String deleteGarmentMessage(String name);
}
