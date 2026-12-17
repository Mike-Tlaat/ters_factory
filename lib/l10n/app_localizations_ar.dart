// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Arabic (`ar`).
class AppLocalizationsAr extends AppLocalizations {
  AppLocalizationsAr([String locale = 'ar']) : super(locale);

  @override
  String get appTitle => 'سارا تكس — إدارة مصنع الملابس';

  @override
  String get loginTitle => 'تسجيل الدخول';

  @override
  String get dashboardTitle => 'لوحة المؤشرات الرئيسية';

  @override
  String get save => 'حفظ';

  @override
  String get cancel => 'إلغاء';

  @override
  String get delete => 'حذف';

  @override
  String get edit => 'تعديل';

  @override
  String get add => 'إضافة';

  @override
  String get search => 'بحث...';

  @override
  String get undo => 'تراجع';

  @override
  String get retry => 'إعادة المحاولة';

  @override
  String get loading => 'جاري التحميل...';

  @override
  String get noData => 'لا توجد بيانات لعرضها';

  @override
  String get genericError => 'تعذر تحميل البيانات، يرجى المحاولة مرة أخرى.';

  @override
  String get confirmDeleteTitle => 'تأكيد الحذف';

  @override
  String get unsavedChangesTitle => 'تجاهل التغييرات؟';

  @override
  String get unsavedChangesMessage => 'لديك بيانات غير محفوظة. هل تريد المغادرة دون حفظ؟';

  @override
  String get discardAndLeave => 'مغادرة دون حفظ';

  @override
  String get keepEditing => 'متابعة التعديل';

  @override
  String get more => 'المزيد';

  @override
  String get printPdf => 'طباعة PDF';

  @override
  String get syncNow => 'مزامنة Drive';
}
