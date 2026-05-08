

import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../controllers/admin_join_requests_controller.dart';
import '../controllers/admin_registered_companies_controller.dart';
import '../widgets/admin_account_card.dart';
import '../widgets/admin_accounts_filter_section.dart';
import '../../admin/pages/admin_shell_page.dart';

import '../../../../data/models/join_request_model.dart';
import '../../../../data/models/company_join_details_model.dart';
import '../../../../data/models/registered_company_model.dart';
import '../controllers/admin_home_controller.dart';
import '../../../shared/theme/app_theme.dart';

import '../widgets/add_company_dialog.dart';

import '../widgets/edit_company_dialog.dart';

// تصفية إدارة الحسابات: عرض الشركات المسجلة أو الشركات المعلقة
enum AdminAccountsFilter {
  registeredCompanies,
  pendingCompanies,
}

/// صفحة إدارة حسابات الشركات للمسؤول.
/// تتيح عرض الشركات المسجلة والشركات المعلقة، وتدعم قبول/رفض طلبات الانضمام.
class AdminAccountsPage extends StatefulWidget {
  const AdminAccountsPage({super.key});

  @override
  State<AdminAccountsPage> createState() => _AdminAccountsPageState();
}

class _AdminAccountsPageState extends State<AdminAccountsPage> {
  // كنترولر طلبات الانضمام المعلقة
  final AdminJoinRequestsController pendingCompaniesController =
      AdminJoinRequestsController();

  // كنترولر الشركات المسجلة والمعتمدة
  final AdminRegisteredCompaniesController registeredCompaniesController =
      AdminRegisteredCompaniesController();

  // كنترولر الصفحة الرئيسية (لتحديث الإحصائيات بعد كل إجراء)
  final AdminHomeController homeController = AdminHomeController();

  // الفلتر المحدد حالياً (افتراضي: الشركات المسجلة)
  AdminAccountsFilter selectedFilter =
      AdminAccountsFilter.registeredCompanies;

  @override
  void initState() {
    super.initState();

    // نُسجّل الصفحة كمستمع للكنترولرين لإعادة البناء عند أي تغيير
    pendingCompaniesController.addListener(_refreshPage);
    registeredCompaniesController.addListener(_refreshPage);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;

      // نحمّل طلبات الانضمام المعلقة فور فتح الصفحة
      pendingCompaniesController.loadPendingJoinRequests();
    });
  }

  @override
  void dispose() {
    // نفك ارتباط المستمعين لتجنب استدعاء الدالة بعد إغلاق الصفحة
    pendingCompaniesController.removeListener(_refreshPage);
    registeredCompaniesController.removeListener(_refreshPage);

    pendingCompaniesController.dispose();
    registeredCompaniesController.dispose();

    super.dispose();
  }

  // دالة تُعيد بناء الصفحة عند إطلاق notifyListeners من أي كنترولر
  void _refreshPage() {
    if (mounted) {
      setState(() {});
    }
  }

  /// تعرض نافذة تأكيد لحذف شركة مسجلة.
  /// تُستدعى عند ضغط زر الحذف في كارد شركة مسجلة.
  Future<void> _showDeleteCompanyDialog(RegisteredCompanyModel company) async {
    if (!mounted) return;

    await showDialog(
      context: context,
      barrierDismissible: true,
      builder: (dialogContext) {
        return Directionality(
          textDirection: TextDirection.rtl,
          child: AlertDialog(
            backgroundColor: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(24),
            ),
            title: const Text(
              'تأكيد الحذف',
              textAlign: TextAlign.right,
              style: TextStyle(
                fontWeight: FontWeight.w800,
                color: AppColors.textDark,
              ),
            ),
            content: Text(
              'هل أنتِ متأكدة من حذف شركة ${company.companyName}؟',
              textAlign: TextAlign.right,
              style: const TextStyle(
                fontWeight: FontWeight.w700,
                color: AppColors.textGrey,
              ),
            ),
            actions: [
              TextButton(
                onPressed: () {
                  Navigator.of(dialogContext).pop();
                },
                child: const Text(
                  'إلغاء',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    color: AppColors.textDark,
                  ),
                ),
              ),
              TextButton(
                onPressed: () async {
                  Navigator.of(dialogContext).pop();
                  await _handleRegisteredCompanyDelete(company);
                },
                child: const Text(
                  'حذف',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    color: Color(0xFFDC2626),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  /// تُنفذ حذف (رفض) شركة مسجلة بعد تأكيد المسؤول.
  /// تُحدّث إحصائيات الصفحة الرئيسية بعد الحذف، ثم تعرض رسالة إتمام.
  Future<void> _handleRegisteredCompanyDelete(
    RegisteredCompanyModel company,
  ) async {
    try {
      await registeredCompaniesController.rejectRegisteredCompany(
        company.companyId,
      );

      await homeController.loadHomeStats();

      if (!mounted) return;

      await _showCompletionDialog('تم تحديث حالة الشركة إلى مرفوضة بنجاح');
    } catch (e) {
      if (!mounted) return;

      await showDialog(
        context: context,
        builder: (dialogContext) {
          return Directionality(
            textDirection: TextDirection.rtl,
            child: AlertDialog(
              backgroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(24),
              ),
              title: const Text(
                'حدث خطأ',
                textAlign: TextAlign.right,
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  color: Color(0xFFB91C1C),
                ),
              ),
              content: const Text(
                'تعذر تحديث حالة الشركة، حاولي مرة أخرى',
                textAlign: TextAlign.right,
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: AppColors.textGrey,
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () {
                    Navigator.of(dialogContext).pop();
                  },
                  child: const Text(
                    'حسناً',
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      color: AppColors.textDark,
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      );
    }
  }

  Future<void> _showEditCompanyDialog(RegisteredCompanyModel company) async {
  if (!mounted) return;

  await showDialog(
    context: context,
    barrierDismissible: true,
    builder: (dialogContext) {
      return EditCompanyDialog(
        companyName: company.companyName,
        email: company.email,
        phoneNumber: company.phoneNumber,
        commercialRegistrationNumber: company.commercialRegistrationNumber,
        onSave: ({
          required companyName,
          required email,
          required phoneNumber,
          required commercialRegistrationNumber,
        }) async {
          await registeredCompaniesController.updateRegisteredCompany(
            companyId: company.companyId,
            companyName: companyName,
            email: email,
            phoneNumber: phoneNumber,
            commercialRegistrationNumber: commercialRegistrationNumber,
          );

          await registeredCompaniesController.loadRegisteredCompanies();
          await homeController.loadHomeStats();
        },
      );
    },
  );
}

  @override
  Widget build(BuildContext context) {
    // عنوان القسم يتغير حسب الفلتر المحدد
    final String sectionTitle = _getSectionTitle();

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: Colors.white,
        body: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
                child: Row(
                  children: [
                    const Text(
                      'إدارة الحسابات',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textDark,
                      ),
                    ),
                    const Spacer(),
                    Row(
                      children: [
                        IconButton(
                          icon: const Icon(
                            Icons.support_agent_rounded,
                            color: AppColors.textDark,
                            size: 24,
                          ),
                          onPressed: () {
                            AdminShellPage.shellKey.currentState?.changeTab(2);
                          },
                        ),
                        IconButton(
                          icon: const Icon(
                            Icons.notifications_none_rounded,
                            color: AppColors.textDark,
                            size: 24,
                          ),
                          onPressed: () {},
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              const Divider(height: 1, color: AppColors.divider),
              Expanded(
                child: SingleChildScrollView(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      AdminAccountsFilterSection(
                        selectedFilter: selectedFilter,
                        onFilterSelected: (filter) {
                          setState(() {
                            selectedFilter = filter;
                          });

                          if (filter ==
                                  AdminAccountsFilter.registeredCompanies &&
                              registeredCompaniesController.companies.isEmpty &&
                              !registeredCompaniesController.isLoading) {
                            registeredCompaniesController
                                .loadRegisteredCompanies();
                          }

                          if (filter == AdminAccountsFilter.pendingCompanies &&
                              pendingCompaniesController.requests.isEmpty &&
                              !pendingCompaniesController.isLoading) {
                            pendingCompaniesController
                                .loadPendingJoinRequests();
                          }
                        },
                      ),
                      const SizedBox(height: 16),

                      // زر إضافة شركة جديد يظهر في صفحة إدارة الحسابات.
                      // حالياً الزر مخصص للواجهة فقط، وسيتم ربطه لاحقاً بفورم إضافة الشركة.
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton.icon(
                          onPressed: () {
  showDialog(
    context: context,
    barrierDismissible: true,
    builder: (dialogContext) {
      return  AddCompanyDialog(

         onSuccess: () {
    registeredCompaniesController.loadRegisteredCompanies();
    homeController.loadHomeStats();
  },

      );
    },
  );
},
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.btnStart,
                            foregroundColor: Colors.white,
                            elevation: 0,
                            padding: const EdgeInsets.symmetric(vertical: 16),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(18),
                            ),
                          ),
                          icon: const Icon(Icons.add_business_rounded),
                          label: const Text(
                            'إضافة شركة',
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 15,
                            ),
                          ),
                        ),
                      ),

                      const SizedBox(height: 16),
                      Text(
                        sectionTitle,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textDark,
                        ),
                      ),
                      const SizedBox(height: 12),
                      _buildCurrentSection(),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// تبني القسم الحالي (Cards) حسب الفلتر المحدد.
  Widget _buildCurrentSection() {
    switch (selectedFilter) {
      case AdminAccountsFilter.registeredCompanies:
        if (registeredCompaniesController.isLoading) {
          return const Padding(
            padding: EdgeInsets.only(top: 32),
            child: Center(
              child: CircularProgressIndicator(),
            ),
          );
        }

        if (registeredCompaniesController.errorMessage != null) {
          return Padding(
            padding: const EdgeInsets.only(top: 24),
            child: Center(
              child: Text(
                registeredCompaniesController.errorMessage!,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Colors.red,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          );
        }

        if (registeredCompaniesController.companies.isEmpty) {
          return Padding(
            padding: const EdgeInsets.only(top: 24),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 24),
              decoration: BoxDecoration(
                color: AppColors.fieldBg,
                borderRadius: BorderRadius.circular(24),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 72,
                    height: 72,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: const Icon(
                      Icons.apartment_outlined,
                      size: 32,
                      color: AppColors.textGrey,
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'لا توجد شركات مسجلة حالياً',
                    style: TextStyle(
                      fontSize: 15,
                      color: AppColors.textGrey,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          );
        }

        return Column(
          children: registeredCompaniesController.companies.map((company) {
            return AdminAccountCard(
  companyName: company.companyName,
  statusText: company.statusText,
  showDetailsButton: false,
  onEditTap: () async {
    await _showEditCompanyDialog(company);
  },
  onDeleteTap: () async {
    await _showDeleteCompanyDialog(company);
  },
);
          }).toList(),
        );

      case AdminAccountsFilter.pendingCompanies:
        if (pendingCompaniesController.isLoading) {
          return const Padding(
            padding: EdgeInsets.only(top: 32),
            child: Center(
              child: CircularProgressIndicator(),
            ),
          );
        }

        if (pendingCompaniesController.errorMessage != null) {
          return Padding(
            padding: const EdgeInsets.only(top: 24),
            child: Center(
              child: Text(
                pendingCompaniesController.errorMessage!,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Colors.red,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          );
        }

        if (pendingCompaniesController.requests.isEmpty) {
          return Padding(
            padding: const EdgeInsets.only(top: 24),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 24),
              decoration: BoxDecoration(
                color: AppColors.fieldBg,
                borderRadius: BorderRadius.circular(24),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 72,
                    height: 72,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: const Icon(
                      Icons.hourglass_empty_rounded,
                      size: 32,
                      color: AppColors.textGrey,
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'لا توجد شركات معلقة حالياً',
                    style: TextStyle(
                      fontSize: 15,
                      color: AppColors.textGrey,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          );
        }

        return Column(
          children: pendingCompaniesController.requests.map((request) {
            return AdminAccountCard(
              companyName: request.companyName,
              statusText: 'بإنتظار الموافقة',
              showDetailsButton: true,
              onDetailsTap: () async {
                await _showRequestDetailsDialog(request);
              },
            );
          }).toList(),
        );
    }
  }

  /// تعيد عنوان القسم بناءً على الفلتر المحدد.
  String _getSectionTitle() {
    switch (selectedFilter) {
      case AdminAccountsFilter.registeredCompanies:
        return 'حسابات الشركات المسجلة';
      case AdminAccountsFilter.pendingCompanies:
        return 'حسابات الشركات المعلقة';
    }
  }

  /// تحوّل Timestamp من Firestore إلى نص تاريخ مقروء.
  String _formatRequestDate(Timestamp? timestamp) {
    if (timestamp == null) return 'تاريخ غير متوفر';

    final date = timestamp.toDate();
    return '${date.day}/${date.month}/${date.year}';
  }

  /// تعرض نافذة إتمام العملية بعد نجاح أي إجراء.
  Future<void> _showCompletionDialog(String message) async {
    if (!mounted) return;

    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return Directionality(
          textDirection: TextDirection.rtl,
          child: AlertDialog(
            backgroundColor: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(24),
            ),
            title: const Text(
              'تمت العملية',
              textAlign: TextAlign.right,
              style: TextStyle(
                fontWeight: FontWeight.w800,
                color: AppColors.textDark,
              ),
            ),
            content: Text(
              message,
              textAlign: TextAlign.right,
              style: const TextStyle(
                fontWeight: FontWeight.w700,
                color: AppColors.textGrey,
              ),
            ),
            actions: [
              TextButton(
                onPressed: () {
                  Navigator.of(dialogContext).pop();
                },
                child: const Text(
                  'حسناً',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    color: AppColors.textDark,
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  /// تُنفذ إجراء المسؤول على طلب انضمام (قبول أو رفض).
  /// تُحدّث بيانات الشركات وإحصائيات الصفحة الرئيسية بعد الإجراء.
  Future<void> _handleRequestAction({
    required JoinRequestModel request,
    required String newStatus,
  }) async {
    try {
      await pendingCompaniesController.handleJoinRequestAction(
        requestId: request.id,
        companyId: request.companyId,
        newStatus: newStatus,
      );

      await pendingCompaniesController.loadPendingJoinRequests();
      await registeredCompaniesController.loadRegisteredCompanies();
      await homeController.loadHomeStats();

      if (!mounted) return;

      await _showCompletionDialog(
        newStatus == 'approved'
            ? 'تم قبول طلب الانضمام بنجاح'
            : 'تم رفض طلب الانضمام بنجاح',
      );
    } catch (e) {
      if (!mounted) return;

      await showDialog(
        context: context,
        builder: (dialogContext) {
          return Directionality(
            textDirection: TextDirection.rtl,
            child: AlertDialog(
              backgroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(24),
              ),
              title: const Text(
                'حدث خطأ',
                textAlign: TextAlign.right,
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  color: Color(0xFFB91C1C),
                ),
              ),
              content: const Text(
                'تعذر تنفيذ العملية، حاولي مرة أخرى',
                textAlign: TextAlign.right,
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: AppColors.textGrey,
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () {
                    Navigator.of(dialogContext).pop();
                  },
                  child: const Text(
                    'حسناً',
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      color: AppColors.textDark,
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      );
    }
  }

  /// تفتح نافذة تفاصيل طلب الانضمام مع أزرار القبول/الرفض.
  /// تُستدعى عند ضغط "عرض التفاصيل" في كارد شركة معلقة.
  Future<void> _showRequestDetailsDialog(JoinRequestModel request) async {
    try {
      final CompanyJoinDetailsModel companyDetails =
          await pendingCompaniesController.loadCompanyDetails(request.companyId);

      if (!mounted) return;

      await showDialog(
        context: context,
        barrierDismissible: true,
        builder: (dialogContext) {
          return Directionality(
            textDirection: TextDirection.rtl,
            child: AlertDialog(
              backgroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(24),
              ),
              titlePadding: const EdgeInsets.fromLTRB(24, 20, 24, 0),
              contentPadding: const EdgeInsets.fromLTRB(24, 18, 24, 10),
              actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              title: const Text(
                'تفاصيل طلب الانضمام',
                textAlign: TextAlign.right,
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 18,
                  color: AppColors.textDark,
                ),
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _DetailsItem(
                    label: 'اسم الشركة',
                    value: companyDetails.companyName.isEmpty
                        ? request.companyName
                        : companyDetails.companyName,
                  ),
                  const SizedBox(height: 14),
                  _DetailsItem(
                    label: 'السجل التجاري',
                    value:
                        companyDetails.commercialRegistrationNumber.isEmpty
                            ? 'غير متوفر'
                            : companyDetails.commercialRegistrationNumber,
                  ),
                  const SizedBox(height: 14),
                  _DetailsItem(
                    label: 'تاريخ طلب الانضمام',
                    value: _formatRequestDate(request.requestedAt),
                  ),
                ],
              ),
              actions: [
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () async {
                          Navigator.of(dialogContext).pop();
                          await _handleRequestAction(
                            request: request,
                            newStatus: 'rejected',
                          );
                        },
                        style: OutlinedButton.styleFrom(
                          side: const BorderSide(color: Color(0xFFFCA5A5)),
                          foregroundColor: const Color(0xFFB91C1C),
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                        ),
                        child: const Text(
                          'رفض الطلب',
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: () async {
                          Navigator.of(dialogContext).pop();
                          await _handleRequestAction(
                            request: request,
                            newStatus: 'approved',
                          );
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.btnStart,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                        ),
                        child: const Text(
                          'قبول الطلب',
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          );
        },
      );
    } catch (e) {}
  }
}

/// ويجت داخلي يعرض حقلاً واحداً من تفاصيل الشركة (label + value) في نافذة التفاصيل.
class _DetailsItem extends StatelessWidget {
  final String label;
  final String value;

  const _DetailsItem({
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          textAlign: TextAlign.right,
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: AppColors.textGrey,
          ),
        ),
        const SizedBox(height: 6),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          decoration: BoxDecoration(
            color: AppColors.fieldBg,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w800,
              color: AppColors.textDark,
            ),
          ),
        ),
      ],
    );
  }
}