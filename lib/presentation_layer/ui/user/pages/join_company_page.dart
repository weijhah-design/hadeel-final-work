// استيراد مكتبة فلاتر والثيم والويدجتات والمديلات والخدمات
import 'package:flutter/material.dart';
import '../../../shared/theme/app_theme.dart';
import '../../../shared/widgets/app_widgets.dart';
import '../../../../data/models/company_model.dart';
import '../../../../microservices/company_service/company_service.dart';
import 'company_details_page.dart';

// صفحة البحث عن شركة نقل للانضمام إليها
class JoinCompanyPage extends StatefulWidget {
  const JoinCompanyPage({super.key});

  @override
  State<JoinCompanyPage> createState() => _JoinCompanyPageState();
}

// حالة صفحة الانضمام
class _JoinCompanyPageState extends State<JoinCompanyPage> {
  String? _selectedUniversity; // الجامعة أو المدينة المختارة للفلترة

  // متغيرات الحالة لجلب البيانات من فيرستور
  bool _isLoading = true;
  String? _errorMessage;
  List<CompanyModel> _companies = []; // قائمة كل الشركات
  List<String> _universities = []; // قائمة المدن المتاحة للفلترة

  @override
  void initState() {
    super.initState();
    _loadCompanies(); // جلب الشركات عند فتح الصفحة
  }

  // دالة تجلب الشركات من خدمة الشركات (CompanyService)
  Future<void> _loadCompanies() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final companies = await CompanyService.instance.fetchCompanies();
      // استخراج المدن الفريدة من قائمة الشركات لاستخدامها في الفلتر
      final unis = companies
          .map((c) => c.city)
          .where((u) => u.isNotEmpty)
          .toSet()
          .toList();
      unis.sort(); // ترتيب أبجدي

      setState(() {
        _companies = companies;
        _universities = unis;
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _errorMessage = 'تعذّر تحميل قائمة الشركات. يرجى التحقق من اتصالك.';
        _isLoading = false;
      });
    }
  }

  // الحصول على الشركات المفلترة بناءً على اختيار اليوزر
  List<CompanyModel> get _filteredCompanies {
    if (_selectedUniversity == null) return _companies;
    return _companies
        .where((c) => c.city == _selectedUniversity)
        .toList();
  }

  // دالة تفتح صفحة تفاصيل الشركة في نافذة سفلية (Modal)
  void _showCompanyDetails(BuildContext context, CompanyModel company) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        height: MediaQuery.of(context).size.height * 0.85,
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.only(
            topLeft: Radius.circular(24),
            topRight: Radius.circular(24),
          ),
        ),
        child: ClipRRect(
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(24),
            topRight: Radius.circular(24),
          ),
          child: CompanyDetailsPage(
            company: company,
            isModal: true,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // الواجهة الأساسية
    return Directionality(
      textDirection: TextDirection.rtl, // اتجاه عربي
      child: Scaffold(
        backgroundColor: Colors.white,
        appBar: AppBar(
          backgroundColor: Colors.white,
          elevation: 0,
          leading: IconButton(
            icon: const Icon(
              Icons.arrow_back_ios_new,
              color: AppColors.textDark,
              size: 22,
            ),
            onPressed: () => Navigator.pop(context), // زر الرجوع
          ),
          centerTitle: true,
          title: const Text(
            'الانضمام لشركة نقل', // عنوان الصفحة
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              color: AppColors.textDark,
            ),
          ),
          actions: [
            // زر تحديث القائمة يدوياً
            IconButton(
              icon: const Icon(Icons.refresh_rounded, color: AppColors.textGrey),
              tooltip: 'تحديث',
              onPressed: _loadCompanies,
            ),
          ],
        ),
        body: Column(
          children: [
            const SizedBox(height: 10),

            // ── قسم الفلترة حسب المدينة ──
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'اختر المدينة لعرض الشركات المتاحة',
                    style: TextStyle(
                      fontSize: 14,
                      color: AppColors.textGrey.withValues(alpha: 0.8),
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 12),
                  // قائمة منسدلة (Dropdown)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.fieldBg,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<String>(
                        isExpanded: true,
                        value: _selectedUniversity,
                        hint: const Text(
                          'عرض الكل',
                          style: TextStyle(
                            fontSize: 14,
                            color: AppColors.textHint,
                          ),
                        ),
                        icon: const Icon(
                          Icons.keyboard_arrow_down_rounded,
                          color: AppColors.textGrey,
                        ),
                        items: [
                          // خيار عرض كل الشركات
                          const DropdownMenuItem(
                            value: null,
                            child: Text('عرض الكل'),
                          ),
                          // تحويل لستة المدن لخيار في القائمة المنسدلة
                          ..._universities.map(
                            (e) => DropdownMenuItem(
                              value: e,
                              child: Text(
                                e,
                                style: const TextStyle(
                                  fontSize: 14,
                                  color: AppColors.textDark,
                                ),
                              ),
                            ),
                          ),
                        ],
                        onChanged: (v) =>
                            setState(() => _selectedUniversity = v),
                      ),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 20),

            // ── عرض قائمة الشركات بناءً على الحالة ──
            Expanded(child: _buildBody()),
          ],
        ),
      ),
    );
  }

  // ويدجت تبني محتوى الصفحة (تحميل، خطأ، أو القائمة)
  Widget _buildBody() {
    if (_isLoading) {
      return const Center(
        child: CircularProgressIndicator(color: AppColors.btnStart), // دائرة تحميل
      );
    }

    if (_errorMessage != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.cloud_off_rounded, size: 48, color: AppColors.textGrey),
            const SizedBox(height: 16),
            Text(
              _errorMessage!,
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppColors.textGrey, fontSize: 15),
            ),
            const SizedBox(height: 20),
            // زر إعادة محاولة جلب البيانات
            AppPrimaryButton(text: 'إعادة المحاولة', onPressed: _loadCompanies),
          ],
        ),
      );
    }

    if (_filteredCompanies.isEmpty) {
      return Center(
        child: Text(
          _selectedUniversity == null
              ? 'لا توجد شركات مسجّلة حالياً'
              : 'لا توجد شركات متاحة لهذه الجامعة',
          style: TextStyle(
            color: AppColors.textGrey.withValues(alpha: 0.8),
            fontSize: 16,
          ),
        ),
      );
    }

    // عرض لستة الشركات بشكل مرتب
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
      itemCount: _filteredCompanies.length,
      separatorBuilder: (context, index) => const SizedBox(height: 14),
      itemBuilder: (context, i) {
        final company = _filteredCompanies[i];
        return _CompanyCard(
          company: company,
          onTap: () => _showCompanyDetails(context, company),
        );
      },
    );
  }
}

// ── ويدجت بطاقة عرض الشركة ──
class _CompanyCard extends StatelessWidget {
  const _CompanyCard({required this.company, required this.onTap});

  final CompanyModel company;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.divider),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          // ── قسم اسم الشركة ووصفها ──
          Row(
            children: [
              Container(
                width: 50,
                height: 50,
                decoration: BoxDecoration(
                  color: AppColors.fieldBg,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.directions_bus_rounded,
                  color: AppColors.textGrey,
                  size: 26,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      company.name,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textDark,
                      ),
                    ),
                    if (company.description.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        company.description,
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.textGrey,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 14),

          // ── عرض سعر الاشتراك الشهري ──
          if (company.price != '0')
            Row(
              mainAxisAlignment: MainAxisAlignment.start,
              children: [
                const Icon(
                  Icons.credit_card_rounded,
                  size: 16,
                  color: AppColors.green,
                ),
                const SizedBox(width: 6),
                const Text(
                  'السعر: ',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textGrey,
                  ),
                ),
                Text(
                  '${company.price} ريال / شهر',
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textDark,
                  ),
                ),
              ],
            ),

          // ── عرض الجامعة المستهدفة ──
          if (company.university.isNotEmpty) ...[
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.start,
              children: [
                const Icon(
                  Icons.account_balance_rounded,
                  size: 15,
                  color: AppColors.textGrey,
                ),
                const SizedBox(width: 6),
                const Text(
                  'الجامعة: ',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textGrey,
                  ),
                ),
                Expanded(
                  child: Text(
                    company.university,
                    style: const TextStyle(fontSize: 13, color: AppColors.textDark),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ],

          // ── عرض حي مقر الشركة ──
          if (company.district.isNotEmpty) ...[
            const SizedBox(height: 6),
            Row(
              mainAxisAlignment: MainAxisAlignment.start,
              children: [
                const Icon(
                  Icons.location_city_rounded,
                  size: 15,
                  color: AppColors.textGrey,
                ),
                const SizedBox(width: 6),
                const Text(
                  'الحي: ',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textGrey,
                  ),
                ),
                Text(
                  company.district,
                  style: const TextStyle(fontSize: 13, color: AppColors.textDark),
                ),
              ],
            ),
          ],

          const SizedBox(height: 14),

          // ── زر الانتقال لتفاصيل الانضمام ──
          AppPrimaryButton(text: 'عرض التفاصيل والانضمام', onPressed: onTap),
        ],
      ),
    );
  }
}
