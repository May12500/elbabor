import 'package:elbabor/data/services/currency_service.dart';
import 'package:elbabor/modules/common/message/viewmodels/message_tab_viewmodel.dart';
import 'package:elbabor/modules/home/viewmodels/driver_dashboard_viewmodel.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import '../../../../../app/routes/app_routes.dart';
import '../../../../../app/themes/app_colors.dart';
import '../../../../../app/themes/app_text_styles.dart';
import '../../../../../app/widgets/custom_button.dart';
import '../../../../../app/widgets/custom_loader.dart';
import '../../../../../data/services/firebase_service.dart';
import '../../../../data/models/trip_model.dart';
import '../viewmodels/driver_home_viewmodel.dart';

class DriverHomeTab extends StatelessWidget {
  DriverHomeTab({super.key});

  final vm = Get.put(DriverHomeViewModel());

  @override
  Widget build(BuildContext context) {
    final driverId = FirebaseService.currentUserId;

    if (driverId == null) {
      return CustomLoader(message: "driver_not_logged".tr);
    }

    return Column(
      children: [
        // Enhanced Header Section
        _buildEnhancedHeader(),

        // Content Section
        Expanded(
          child: RefreshIndicator(
            onRefresh: () => vm.refreshData(),
            backgroundColor: AppColors.background,
            color: AppColors.primary,
            child: SingleChildScrollView(
              physics: const ClampingScrollPhysics(),
              padding: const EdgeInsets.only(left: 10, right: 10, bottom: 10, top: 5),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Quick Stats Cards
                  _buildEnhancedStatsGrid(),
                  const SizedBox(height: 24),

                  // Create Trip Button
                  _buildCreateTripButton(),
                  const SizedBox(height: 32),

                  // Active Trips Section
                  _buildEnhancedActiveTripsSection(),
                  const SizedBox(height: 24),

                  // Upcoming Trips Section
                  _buildEnhancedUpcomingTripsSection(),
                  const SizedBox(height: 20),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildEnhancedHeader() {
    return Container(
      padding: EdgeInsets.only(
        top: MediaQuery.of(Get.context!).padding.top + 16,
        bottom: 20,
        left: 20,
        right: 20,
      ),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [AppColors.primary, AppColors.primary.withOpacity(0.9)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: const BorderRadius.only(
          bottomLeft: Radius.circular(25),
          bottomRight: Radius.circular(25),
        ),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withOpacity(0.3),
            blurRadius: 15,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          // Header Row
          Row(
            children: [
              // Profile and Welcome
              Expanded(
                child: Obx(() {
                  final driver = vm.driverProfile.value;
                  return Row(
                    children: [
                      // Profile Avatar
                      Container(
                        width: 50,
                        height: 50,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: Colors.white.withOpacity(0.3),
                            width: 2,
                          ),
                        ),
                        child: ClipOval(
                          child: driver?.photoUrl != null
                              ? Image.network(
                                  driver!.photoUrl!,
                                  fit: BoxFit.cover,
                                  errorBuilder: (context, error, stackTrace) {
                                    return Container(
                                      color: Colors.white.withOpacity(0.2),
                                      child: const Icon(Icons.person, color: Colors.white),
                                    );
                                  },
                                )
                              : Container(
                                  color: Colors.white.withOpacity(0.2),
                                  child: const Icon(Icons.person_rounded, color: Colors.white),
                                ),
                        ),
                      ),
                      const SizedBox(width: 12),

                      // Welcome Text
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              vm.currentGreeting.value,
                              style: const TextStyle(
                                color: Colors.white70,
                                fontSize: 14,
                                fontWeight: FontWeight.w400,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              driver?.name.split(' ').first ?? 'Driver',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 18,
                                fontWeight: FontWeight.w600,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                    ],
                  );
                }),
              ),

              // Notification Button with live unread badge
              Obx(() {
                final messagesVm = Get.isRegistered<MessagesViewModel>()
                    ? Get.find<MessagesViewModel>()
                    : Get.put(MessagesViewModel());
                final unreadCount = messagesVm.totalUnreadCount.value;

                return Container(
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.15),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: IconButton(
                    icon: Badge(
                      isLabelVisible: unreadCount > 0,
                      label: Text(
                        unreadCount > 99 ? '99+' : '$unreadCount',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      backgroundColor: AppColors.error,
                      child: Icon(
                        unreadCount > 0
                            ? Icons.notifications_active_rounded
                            : Icons.notifications_none_rounded,
                        color: Colors.white,
                      ),
                    ),
                    onPressed: () => _showNotificationsSheet(unreadCount),
                    tooltip: 'notifications'.tr,
                  ),
                );
              }),
            ],
          ),
          const SizedBox(height: 16),

          // Stats Summary
          Obx(() {
            if (vm.statsLoading.value) {
              return const SizedBox(
                height: 40,
                child: Center(
                  child: SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                    ),
                  ),
                ),
              );
            }

            return Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _buildHeaderStatItem('today_trips'.tr, '${vm.todayTrips}'),
                _buildHeaderStatItem('completion_rate'.tr, '${vm.completionRate.toStringAsFixed(0)}%'),
                _buildHeaderStatItem('earnings'.tr, CurrencyService.instance.formatPrice(vm.totalEarnings)),
              ],
            );
          }),
        ],
      ),
    );
  }

  void _showNotificationsSheet(int unreadCount) {
    Get.bottomSheet(
      Container(
        padding: const EdgeInsets.all(20),
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'notifications'.tr,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => Get.back(),
                ),
              ],
            ),
            const Divider(),
            const SizedBox(height: 8),
            if (unreadCount > 0)
              ListTile(
                leading: CircleAvatar(
                  backgroundColor: AppColors.primary.withOpacity(0.1),
                  child: Icon(Icons.message_rounded, color: AppColors.primary),
                ),
                title: Text(
                  '$unreadCount nouveau(x) message(s)',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: const Text('Appuyez pour ouvrir vos conversations'),
                trailing: const Icon(Icons.arrow_forward_ios, size: 16),
                onTap: () {
                  Get.back();
                  if (Get.isRegistered<DriverDashboardViewModel>()) {
                    Get.find<DriverDashboardViewModel>().changeTab(2);
                  }
                },
              )
            else
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 20),
                child: Column(
                  children: [
                    Icon(
                      Icons.notifications_none_rounded,
                      size: 48,
                      color: Colors.grey.shade400,
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      'Aucune nouvelle notification',
                      style: TextStyle(
                        fontSize: 15,
                        color: Colors.grey,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                icon: const Icon(Icons.chat_bubble_outline),
                label: const Text('Voir les messages'),
                onPressed: () {
                  Get.back();
                  if (Get.isRegistered<DriverDashboardViewModel>()) {
                    Get.find<DriverDashboardViewModel>().changeTab(2);
                  }
                },
              ),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  Widget _buildHeaderStatItem(String label, String value) {
    return Column(
      children: [
        Text(
          value,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 16,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: const TextStyle(
            color: Colors.white70,
            fontSize: 12,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }

  Widget _buildEnhancedStatsGrid() {
    return Obx(() {
      if (vm.statsLoading.value) {
        return SizedBox(
          height: 140,
          child: Center(
            child: CircularProgressIndicator(color: AppColors.primary),
          ),
        );
      }

      final driver = vm.driverProfile.value;
      return GridView.count(
        crossAxisCount: 2,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        crossAxisSpacing: 16,
        mainAxisSpacing: 16,
        childAspectRatio: 1.4,
        children: [
          _buildEnhancedStatCard(
            icon: Icons.directions_car_rounded,
            title: 'today_trips'.tr,
            value: '${vm.todayTrips}',
            subtitle: 'trips_today'.tr,
            color: AppColors.primary,
          ),
          _buildEnhancedStatCard(
            icon: Icons.star_rounded,
            title: 'driver_rating'.tr,
            value: driver?.rating.toStringAsFixed(1) ?? '0.0',
            subtitle: 'average_rating'.tr,
            color: AppColors.info,
          ),
        ],
      );
    });
  }

  Widget _buildEnhancedStatCard({
    required IconData icon,
    required String title,
    required String value,
    required String subtitle,
    required Color color,
  }) {
    return Container(
      constraints: const BoxConstraints(
        minHeight: 120,
      ),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
        border: Border.all(
          color: color.withOpacity(0.1),
          width: 1,
        ),
      ),
      padding: const EdgeInsets.all(14),
      child: Column(
