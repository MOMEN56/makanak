class AppStrings {
  const AppStrings._();

  // General App & Cart
  static const removeSelection = 'إلغاء التحديد';
  static const cartWriteFailed = 'تعذر حفظ المنتج في السلة. حاول مرة أخرى.';
  static const addToCartChecking = 'جاري التحقق...';
  static const appTitle = 'مكانك';
  static const cartTitle = 'سلة المشتريات';
  static const cartEmpty = 'السلة فارغة';
  static const product = 'منتج';
  static const continueText = 'متابعة';
  // Address Form
  static const addAddress = 'إضافة عنوان';
  static const addressNameHint = 'شارع النصر سموحة';
  static const addressName = 'اسم العنوان';
  static const street = 'الشارع';
  static const phoneNumber = 'رقم التليفون';
  static const floor = 'الدور';
  static const buildingNumber = 'رقم العمارة';
  static const apartmentNumber = 'رقم الشقة';
  static const deliveryNotesHint = 'أي ملاحظات للتوصيل';
  static const notes = 'ملاحظات';
  static const saving = 'جاري الحفظ...';
  static const saveAddressAndContinue = 'حفظ العنوان والمتابعة';
  // Checkout & Order Confirmation
  static const confirmOrder = 'تأكيد الطلب';
  static const confirmingOrder = 'جاري تأكيد الطلب...';
  static const noSavedAddresses = 'لا توجد عناوين محفوظة';
  static const addressSaveError = 'حدث خطأ أثناء حفظ العنوان';
  static const addressLoadError = 'حدث خطأ أثناء تحميل العناوين';
  static const defaultAddressError = 'حدث خطأ أثناء تحديد العنوان الرئيسي';
  static const orderConfirmError = 'حدث خطأ أثناء تأكيد الطلب';
  // Cart Availability
  static const cartAvailabilityCheckFailed =
      'تعذر التحقق من توفر المنتجات، حاول مرة أخرى.';
  static const productAvailabilityCheckFailed =
      'تعذر التحقق من توفر المنتج، حاول مرة أخرى.';
  static const productOutOfStock = 'نفد من المخزون';
  static const productUnavailableNow = 'غير متاح الآن';
  static const outOfStockProductsRemovedFromCart =
      'بعض المنتجات نفدت من المخزون وتم حذفها من السلة.';
  static const unavailableProductsRemovedFromCart =
      'بعض المنتجات لم تعد متاحة وتم حذفها من السلة.';
  static const invalidProduct = 'بيانات المنتج غير صالحة';
  static const invalidAddress = 'بيانات العنوان غير صالحة';
  // Checkout Steps & Totals
  static const deliveryAddress = 'عنوان التوصيل';
  static const chooseDeliveryAddress = 'اختيار عنوان التوصيل';
  static const useThisAddress = 'استخدام هذا العنوان';
  static const change = 'تغيير';
  static const defaultAddress = 'العنوان الأساسي';
  static const makeDefault = 'اجعله أساسي';
  static const cart = 'السلة';
  static const address = 'العنوان';
  static const confirmation = 'التأكيد';
  static const productsTotal = 'إجمالي المنتجات';
  static const deliveryPrice = 'سعر التوصيل';
  static const freeDelivery = 'مجانًا';
  static const orderTotal = 'إجمالي الطلب';
  static const currency = 'ج.م';
  static const trackOrder = 'تتبع طلبي';
  // Routing & Data Availability
  static const shopDataUnavailable = 'بيانات المحل غير متاحة';
  static const productDataUnavailable = 'بيانات المنتج غير متاحة';
  static const routeDataUnavailable = 'تعذر فتح هذه الشاشة الآن.';
  static const routeNotFound = 'الصفحة غير متاحة';
  static const requiredFieldMessage = 'هذا الحقل مطلوب';
  static const phoneRequired = 'رقم الهاتف مطلوب';
  static const phoneDigitsOnly = 'رقم الهاتف يجب أن يحتوي على أرقام فقط';
  static const phoneLength = 'رقم الهاتف يجب أن يكون 11 رقم';
  static const phonePrefix =
      'رقم الهاتف يجب أن يبدأ بـ 010 أو 011 أو 012 أو 015';
  // Product Actions
  static const addToCart = 'أضف للسلة';
  static const productSearchHint = 'نفسك تجيب إيه؟';
  // Account & Navigation
  static const account = 'الحساب';
  static const savedAddresses = 'العناوين المحفوظة';
  static const signOut = 'تسجيل الخروج';
  static const goToShopsList = 'الذهاب لقائمة المحلات';
  static const retry = 'إعادة المحاولة';
  static const releaseErrorTitle = 'حصلت مشكلة تقنية';
  static const releaseErrorAction = 'العودة للرئيسية';

  // Main Navigation
  static const home = 'الرئيسية';
  static const orderHistory = 'سجل الطلبات';
  // Admin Notification Screen
  static const adminNotificationViewTitle = 'إرسال إشعار داخلي';
  static const adminNotificationViewSubtitle =
      'هذه شاشة داخلية للإدارة لإرسال إشعارات يدوية للمستخدمين المسجلين فقط.';
  static const adminNotificationFormTitle = 'بيانات الإشعار';
  static const adminNotificationFormSubtitle =
      'اترك معرف المستخدم فارغًا لإرسال الإشعار لكل المستخدمين.';
  static const adminNotificationTitleLabel = 'عنوان الإشعار';
  static const adminNotificationTitleHint = 'مثال: عرض جديد';
  static const adminNotificationBodyLabel = 'محتوى الإشعار';
  static const adminNotificationBodyHint = 'مثال: خصم خاص لفترة محدودة';
  static const adminNotificationUserIdLabel = 'معرف المستخدم';
  static const adminNotificationUserIdHint =
      'اختياري - للإرسال إلى مستخدم واحد';
  static const adminNotificationSendButton = 'إرسال الإشعار';
  static const adminNotificationSending = 'جارٍ إرسال الإشعار...';
  static const adminNotificationSuccess = 'تم إرسال الإشعار بنجاح';
  static const adminNotificationTitleRequired = 'عنوان الإشعار مطلوب';
  static const adminNotificationBodyRequired = 'محتوى الإشعار مطلوب';
  static const adminNotificationUserIdRequired = 'معرف المستخدم مطلوب';
  static const adminNotificationAuthRequired =
      'يجب تسجيل الدخول بحساب إداري قبل إرسال الإشعار.';
  static const adminNotificationPermissionError =
      'حسابك الحالي غير مصرح له بإرسال الإشعارات.';
  static const adminNotificationInvalidPayload =
      'بيانات الإشعار غير مكتملة. راجع العنوان والمحتوى ثم حاول مرة أخرى.';
  static const adminNotificationServerError =
      'خدمة الإشعارات غير متاحة الآن. حاول مرة أخرى بعد قليل.';
  static const adminNotificationSendError =
      'تعذر إرسال الإشعار الآن. حاول مرة أخرى بعد قليل.';
  static const adminNotificationAccessDenied = 'هذه الشاشة مخصصة للإدارة فقط.';
  static const adminNotificationAccessHint =
      'لن يتم إرسال أي إشعارات من هذه الشاشة إلا بحساب يحمل دور admin.';
  // Order History
  static const orderHistorySubtitle =
      'كل طلباتك السابقة في مكان واحد مع حالة الطلب وتفاصيله.';
  static const orderHistoryOverviewTitle = 'ملخص الطلبات';
  static const orderHistoryOverviewSubtitle =
      'راجع إجمالي طلباتك والمدفوعات بسرعة.';
  static const orderHistoryOrdersCount = 'عدد الطلبات';
  static const orderHistoryDeliveredCount = 'تم توصيله';
  static const orderLatestOrders = 'آخر الطلبات';
  static const orderHistorySectionSubtitle =
      'اسحب يمين ويسار لعرض الطلبات واضغط على أي طلب للتفاصيل.';
  static const orderHistoryEmpty = 'لا توجد طلبات سابقة حتى الآن.';
  static const orderHistoryLoadError =
      'تعذر تحميل الطلبات الآن. حاول مرة أخرى بعد قليل.';
  // Order Details
  static const orderDetails = 'تفاصيل الطلب';
  static const orderDetailsUnavailable = 'بيانات الطلب غير متاحة';
  static const orderDetailsLoadError =
      'تعذر تحميل تفاصيل الطلب الآن. حاول مرة أخرى بعد قليل.';
  static const orderItems = 'المنتجات';
  static const orderItemsLabel = 'عدد المنتجات';
  static const orderDate = 'تاريخ الطلب';
  static const orderDateUnavailable = 'تاريخ غير متاح';
  static const orderStatus = 'الحالة';
  static const orderStatusPending = 'قيد المراجعة';
  static const orderStatusUpdateTitle = 'تحديث الطلب';
  static const paymentMethod = 'طريقة الدفع';
  static const orderPaymentMethodUnavailable = 'غير محدد';
  static const orderTotalPaid = 'إجمالي المدفوع';
  static const orderUnitPrice = 'سعر القطعة';
  static const orderQuantityLabel = 'الكمية';
  static const orderProductTotal = 'إجمالي المنتج';
  static const orderViewDetails = 'عرض التفاصيل';
  static const orderStatusDelivered = 'تم التوصيل';
  static const orderStatusOutForDelivery = 'خرج للتوصيل';
  static const orderStatusRejected = 'رفض';

  // Shops & Products Listing
  static const shopsHeaderTitle = 'نفسك في إيه؟';
  static const shopsSearchHint = 'ابحث عن المكان اللي نفسك فيه..';
  static const shopsEmptySearch = 'لا توجد محلات بهذا الاسم.';
  static const shopsLoadError =
      'تعذر تحميل المحلات الآن. حاول مرة أخرى بعد قليل.';
  static const shopCardAction = 'تسوق';
  static const shopClosedLabel = 'مغلق';
  static const shopClosedNow = 'المحل مغلق حاليًا';
  static const shopWorkingHoursLabel = 'ساعات العمل';
  static const shopWorkingHoursUnavailable = 'ساعات العمل غير محددة';
  static const shopUnavailableNow = 'هذا المحل غير متاح الآن';
  static const productsEmptySearch = 'لا توجد منتجات بهذا الاسم.';
  static const productsLoadError = 'تعذر تحميل المنتجات الآن. حاول مرة أخرى.';
  static const filterTooltip = 'فلتر';
  static const priceSortDefault = 'الترتيب الافتراضي';
  static const priceSortLowToHigh = 'السعر: من الأقل للأعلى';
  static const priceSortHighToLow = 'السعر: من الأعلى للأقل';

  // Auth Screens
  static const authSignInTitle = 'أهلًا بك في مكانك';
  static const authSignInSubtitle =
      'سجّل دخولك للوصول السريع إلى المتاجر والمنتجات ومتابعة طلباتك بسهولة.';
  static const authSignInFormTitle = 'تسجيل الدخول';
  static const authSignInFormSubtitle = 'ابدأ الجلسة بالطريقة المناسبة لك.';
  static const authSignUpTitle = 'أنشئ حسابك في مكانك';
  static const authSignUpSubtitle =
      'أنشئ حسابًا جديدًا لحفظ بياناتك والدخول السريع إلى تجربة تسوق عربية سهلة.';
  static const authSignUpFormTitle = 'حساب جديد';
  // Remote Config
  static const appRemoteConfigLoadingTitle = 'جار التحقق من حالة التطبيق';
  static const appRemoteConfigLoadingSubtitle =
      'لحظات بسيطة ونتأكد أن كل شيء جاهز قبل الدخول.';
  static const appRemoteConfigForceUpdateTitle = 'تحديث مطلوب';
  static const appRemoteConfigMaintenanceTitle = 'صيانة مؤقتة';
  static const appRemoteConfigUpdateNow = 'تحديث الآن';
  static const appRemoteConfigLater = 'لاحقًا';
  static const appRemoteConfigOpeningStore = 'جار فتح صفحة التحديث...';
  static const appRemoteConfigOpenStoreError =
      'تعذر فتح صفحة التحديث الآن. حاول مرة أخرى.';
  static const appRemoteConfigForceUpdateFallbackMessage =
      'يرجى تحديث التطبيق للاستمرار.';
  static const appRemoteConfigMaintenanceFallbackMessage =
      'التطبيق تحت الصيانة حاليًا. حاول مرة أخرى لاحقًا.';
  // Auth Form Fields
  static const authEmail = 'البريد الإلكتروني';
  static const authEmailHint = 'example@email.com';
  static const authPassword = 'كلمة المرور';
  static const authPasswordHint = 'أدخل كلمة المرور';
  static const authSignUpPasswordHint = 'أنشئ كلمة مرور قوية';
  static const authConfirmPassword = 'تأكيد كلمة المرور';
  static const authConfirmPasswordHint = 'أعد كتابة كلمة المرور';
  static const authFullName = 'الاسم الكامل';
  static const authFullNameHint = 'اكتب اسمك كما تحب ظهوره';
  static const authSignInButton = 'دخول';
  static const authCreateAccountButton = 'إنشاء الحساب';
  static const authCreateAccountLink = 'إنشاء حساب';
  static const authHaveNoAccount = 'لسه ما عندكش حساب؟';
  static const authAlreadyHaveAccount = 'عندك حساب بالفعل؟';
  static const authGoogleContinue = 'المتابعة بحساب Google';
  static const authPreparingAccountTitle = 'جار تجهيز حسابك';
  static const authPreparingAccountSubtitle =
      'لحظات بسيطة ونوصلك للصفحة المناسبة.';

  // Auth Loading & Session Messages
  static const authSignInLoading = 'جاري تسجيل الدخول...';
  static const authSignUpLoading = 'جاري إنشاء الحساب...';
  static const authGoogleLoading = 'جاري تجهيز تسجيل الدخول بحساب Google...';
  static const authSignOutLoading = 'جاري تسجيل الخروج...';
  static const authPasswordRecoveryMessage =
      'يمكنك الآن تحديث كلمة المرور من بريد الاستعادة.';
  static const authSessionStartError =
      'تعذر بدء الجلسة الآن. حاول مرة أخرى بعد قليل.';
  static const authSignInError =
      'تعذر تسجيل الدخول الآن. حاول مرة أخرى بعد قليل.';
  static const authSignUpConfirmMessage =
      'تم إنشاء الحساب بنجاح. راجع بريدك الإلكتروني لتأكيد الحساب ثم سجّل الدخول.';
  static const authSignUpError =
      'تعذر إنشاء الحساب الآن. حاول مرة أخرى بعد قليل.';
  static const authProfileSyncError =
      'تعذر تجهيز بيانات الحساب الآن. حاول مرة أخرى بعد قليل.';
  static const authSignOutError =
      'تعذر تسجيل الخروج الآن. حاول مرة أخرى بعد قليل.';
  static const authRequestFailed =
      'تعذر تنفيذ الطلب الآن. حاول مرة أخرى بعد قليل.';

  // Network & Connectivity
  static const networkActionError = 'تحقق من اتصالك بالشبكة ثم حاول مرة أخرى';

  static const noInternetTitle = 'لا يوجد اتصال بالإنترنت';

  static const noInternetSubtitle = 'تحقق من اتصالك بالشبكة ثم حاول مرة أخرى';

  // Google Sign-In
  static const googleSignInStartError =
      'تعذر بدء تسجيل الدخول بحساب Google الآن.';
  static const googleSignInStartLaterError =
      'تعذر بدء تسجيل الدخول بحساب Google الآن. حاول مرة أخرى لاحقًا.';
  static const googleSignInCancelled = 'تم إلغاء تسجيل الدخول بحساب Google.';
  static const googleSignInCompleteError =
      'تعذر إكمال تسجيل الدخول بحساب Google الآن.';
  static const googleSignInError =
      'تعذر تسجيل الدخول بحساب Google الآن. حاول مرة أخرى.';
  static const googleSignInLaunchError =
      'تعذر فتح شاشة تسجيل الدخول بحساب Google الآن.';
  static const googleOAuthContinueMessage =
      'كمّل تسجيل الدخول بحساب Google من الشاشة التي فُتحت.';
  static const googleSignInNetworkError =
      'تعذر تسجيل الدخول بحساب Google الآن بسبب مشكلة اتصال. تحقق من الإنترنت ثم حاول مرة أخرى.';

  // Auth Error Messages
  static const authEmailSendRateLimit =
      'تم إرسال محاولات كثيرة خلال وقت قصير. انتظر قليلًا ثم حاول مرة أخرى.';
  static const authInvalidCredentials =
      'البريد الإلكتروني أو كلمة المرور غير صحيحة.';
  static const authEmailNotConfirmed =
      'فعّلي بريدك الإلكتروني أولًا ثم حاول مرة أخرى.';
  static const authUserAlreadyRegistered =
      'يوجد حساب مسجل بهذا البريد الإلكتروني بالفعل.';
  static const authWeakPassword = 'كلمة المرور ضعيفة. استخدم 8 أحرف على الأقل.';
  static const authNetworkError = 'تحقق من اتصال الإنترنت ثم حاول مرة أخرى.';
  static const authSignUpDisabled =
      'إنشاء الحساب غير متاح الآن. حاول مرة أخرى لاحقًا.';
  static const authInvalidEmail =
      'صيغة البريد الإلكتروني غير مقبولة. جرّب بريدًا آخر.';
  static const authTooManyRequests =
      'تمت محاولات كثيرة خلال وقت قصير. انتظر دقيقة ثم جرّب مرة أخرى ببريد جديد.';
  static const authSignUpFailed =
      'تعذر إنشاء الحساب الآن. راجع البيانات وحاول مرة أخرى.';

  // Auth Validation
  static const authFullNameRequired = 'من فضلك أدخل الاسم الكامل.';
  static const authFullNameTooShort =
      'الاسم الكامل يجب أن يكون 3 أحرف على الأقل.';
  static const authEmailRequired = 'من فضلك أدخل البريد الإلكتروني.';
  static const authEmailInvalid = 'صيغة البريد الإلكتروني غير صحيحة.';
  static const authPasswordRequired = 'من فضلك أدخل كلمة المرور.';
  static const authPasswordTooShort = 'كلمة المرور يجب ألا تقل عن 8 أحرف.';
  static const authConfirmPasswordRequired = 'من فضلك أكد كلمة المرور.';
  static const authPasswordsDoNotMatch = 'كلمتا المرور غير متطابقتين.';
  static const noInternetConnection = "لا يوجد اتصال بالإنترنت";

  // Dynamic Validation Helpers
  static String requiredField(String fieldName) => '$fieldName مطلوب';

  static String maxWords(String fieldName, int maxWords) =>
      '$fieldName يجب ألا يزيد عن $maxWords كلمات';

  static String feminineMaxWords(String fieldName, int maxWords) =>
      '$fieldName يجب ألا يزيد عن $maxWords كلمات';

  // Cart Dynamic Messages
  static String productAddedToCart(String productName, String quantityText) =>
      'تمت إضافة$quantityText $productName إلى';

  static String outOfStockProductRemovedFromCart(String productName) =>
      'المنتج $productName نفد من المخزون وتم حذفه من السلة.';

  static String unavailableProductRemovedFromCart(String productName) =>
      'المنتج $productName لم يعد متاحًا وتم حذفه من السلة.';

  // Price & Shipping Helpers
  static String priceInEgyptianPounds(int price) => '$price جنيه';

  static String shippingPriceText(int shippingPrice) {
    if (shippingPrice <= 0) {
      return freeDelivery;
    }

    return '$shippingPrice $currency';
  }

  // Order Dynamic Helpers
  static String orderStatusUpdated(String status) =>
      'تم تحديث حالة طلبك إلى $status';

  static String orderNumberLabel(String orderId) {
    final normalizedId = orderId.trim();
    if (normalizedId.isEmpty) return 'طلب';

    final shortId =
        normalizedId.length <= 8 ? normalizedId : normalizedId.substring(0, 8);

    return 'طلب #$shortId';
  }

  static String orderItemsCount(int count) => 'عدد المنتجات: $count';
}
