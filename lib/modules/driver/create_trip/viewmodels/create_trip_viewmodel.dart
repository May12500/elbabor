import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../../app/routes/app_routes.dart';
import '../../../../data/models/trip_model.dart';
import '../../../../data/models/trip_segment_model.dart';
import '../../../../data/models/vehicle_info_model.dart';

class CreateTripViewModel extends GetxController {
  final formKey = GlobalKey<FormState>();
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;
  String? editingTripId;

  final segments = <TripSegment>[].obs;
  final currentEditingSegmentIndex = Rx<int?>(null);
  final dateTime = Rx<DateTime?>(null);
  final seatsAvailable = 1.obs;
  final paymentMethod = 'Cash'.obs;
  final isLoading = false.obs;
  final List<String> vehicleTypes = ['Car', 'Van', 'Bus', 'Ferry', 'SUV'];

  final fromCityController = TextEditingController();
  final toCityController = TextEditingController();
  final fromPointController = TextEditingController();
  final toPointController = TextEditingController();
  final priceController = TextEditingController();
  final brandController = TextEditingController();
  final modelController = TextEditingController();
  final plateController = TextEditingController();
  final operatorNameController = TextEditingController();
  final currentSegmentVehicleType = ''.obs;

  // Infos véhicule mémorisées depuis le profil conducteur
  String _savedBrand = '';
  String _savedModel = '';
  String _savedPlate = '';
  String _savedVehicleType = '';

  @override
  void onInit() {
    super.onInit();
    _addListeners();

    final args = Get.arguments;
    if (args != null) {
      if (args is TripModel) {
        loadTripForEdit(args);
      } else if (args is Map<String, dynamic>) {
        loadTripForEdit(TripModel.fromJson(args));
      } else if (args is Map) {
        loadTripForEdit(TripModel.fromJson(Map<String, dynamic>.from(args)));
      }
    }

    _loadDriverVehicleInfo();
  }

  void _addListeners() {
    fromCityController.addListener(updateCurrentSegment);
    toCityController.addListener(updateCurrentSegment);
    fromPointController.addListener(updateCurrentSegment);
    toPointController.addListener(updateCurrentSegment);
    priceController.addListener(updateCurrentSegment);
    brandController.addListener(updateCurrentSegment);
    modelController.addListener(updateCurrentSegment);
    plateController.addListener(updateCurrentSegment);
    operatorNameController.addListener(updateCurrentSegment);
  }

  void _removeListeners() {
    fromCityController.removeListener(updateCurrentSegment);
    toCityController.removeListener(updateCurrentSegment);
    fromPointController.removeListener(updateCurrentSegment);
    toPointController.removeListener(updateCurrentSegment);
    priceController.removeListener(updateCurrentSegment);
    brandController.removeListener(updateCurrentSegment);
    modelController.removeListener(updateCurrentSegment);
    plateController.removeListener(updateCurrentSegment);
    operatorNameController.removeListener(updateCurrentSegment);
  }

  Future<void> _loadDriverVehicleInfo() async {
    try {
      final uid = _auth.currentUser?.uid;
      if (uid == null || uid.isEmpty) return;

      final doc = await _firestore.collection('users').doc(uid).get();
      if (!doc.exists) return;

      final data = doc.data();
      if (data == null) return;

      final vehicleMap = data['vehicle'] is Map
          ? Map<String, dynamic>.from(data['vehicle'] as Map)
          : null;

      _savedBrand = (data['vehicleBrand'] ?? vehicleMap?['brand'] ?? '').toString().trim();
      _savedModel = (data['vehicleModel'] ?? vehicleMap?['model'] ?? '').toString().trim();
      _savedPlate = (data['vehiclePlate'] ?? vehicleMap?['plate'] ?? '').toString().trim();
      _savedVehicleType = (data['vehicleType'] ?? '').toString().trim();

      // Pré-remplir si on crée un nouveau trajet et que les champs sont vides
      if (editingTripId == null) {
        _prefillVehicleFieldsIfEmpty();
      }
    } catch (e) {
      print('Erreur chargement infos véhicule: $e');
    }
  }

  void _prefillVehicleFieldsIfEmpty() {
    bool changed = false;
    _removeListeners();

    if (currentSegmentVehicleType.value.isEmpty &&
        _savedVehicleType.isNotEmpty &&
        vehicleTypes.contains(_savedVehicleType)) {
      currentSegmentVehicleType.value = _savedVehicleType;
      changed = true;
    }

    if (brandController.text.trim().isEmpty && _savedBrand.isNotEmpty) {
      brandController.text = _savedBrand;
      changed = true;
    }
    if (modelController.text.trim().isEmpty && _savedModel.isNotEmpty) {
      modelController.text = _savedModel;
      changed = true;
    }
    if (plateController.text.trim().isEmpty && _savedPlate.isNotEmpty) {
      plateController.text = _savedPlate;
      changed = true;
    }

    _addListeners();
    if (changed) {
      updateCurrentSegment();
    }
  }

  Future<void> _saveDriverVehicleInfo() async {
    try {
      final uid = _auth.currentUser?.uid;
      if (uid == null || uid.isEmpty) return;

      final brand = brandController.text.trim();
      final model = modelController.text.trim();
      final plate = plateController.text.trim();
      final vType = currentSegmentVehicleType.value;

      if (brand.isEmpty && model.isEmpty && plate.isEmpty) return;

      _savedBrand = brand;
      _savedModel = model;
      _savedPlate = plate;
      if (vType.isNotEmpty) _savedVehicleType = vType;

      await _firestore.collection('users').doc(uid).set({
        'vehicleBrand': brand,
        'vehicleModel': model,
        'vehiclePlate': plate,
        if (vType.isNotEmpty) 'vehicleType': vType,
        'vehicle': {
          'brand': brand,
          'model': model,
          'plate': plate,
        },
      }, SetOptions(merge: true));
    } catch (e) {
      print('Erreur sauvegarde infos véhicule: $e');
    }
  }

  void loadTripForEdit(TripModel trip) {
    editingTripId = trip.id;
    segments.assignAll(trip.segments);
    dateTime.value = trip.dateTime;
    seatsAvailable.value = trip.seatsAvailable;
    paymentMethod.value =
        trip.acceptedPaymentMethods.contains('stripe_card') ? 'Credit Card' : 'Cash';
    if (segments.isNotEmpty) setCurrentSegment(0);
  }

  void addSegment() {
    String fromCity = segments.isNotEmpty ? segments.last.toCity : '';
    String fromPoint = segments.isNotEmpty ? segments.last.toPoint : '';

    final bool hasSavedCar = _savedBrand.isNotEmpty || _savedModel.isNotEmpty || _savedPlate.isNotEmpty;
    final String initialType = _savedVehicleType.isNotEmpty ? _savedVehicleType : '';
    final VehicleInfo? initialVehicle =
        (initialType == 'Car' || initialType == 'Van' || initialType == 'SUV') && hasSavedCar
            ? VehicleInfo(brand: _savedBrand, model: _savedModel, plate: _savedPlate)
            : null;

    final newSegment = TripSegment(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      vehicleType: initialType,
      fromPoint: fromPoint,
      toPoint: '',
      fromCity: fromCity,
      toCity: '',
      price: 0.0,
      vehicle: initialVehicle,
    );
    segments.add(newSegment);
    setCurrentSegment(segments.length - 1);
  }

  void removeSegment(int index) {
    segments.removeAt(index);
    if (segments.isEmpty) {
      currentEditingSegmentIndex.value = null;
    } else if (currentEditingSegmentIndex.value == index) {
      currentEditingSegmentIndex.value = segments.length - 1;
      loadSegmentIntoForm(segments.length - 1);
    }
  }

  void setCurrentSegment(int index) {
    currentEditingSegmentIndex.value = index;
    if (index >= 0 && index < segments.length) loadSegmentIntoForm(index);
  }

  void loadSegmentIntoForm(int index) {
    _removeListeners();

    final segment = segments[index];
    fromCityController.text = segment.fromCity;
    toCityController.text = segment.toCity;
    fromPointController.text = segment.fromPoint;
    toPointController.text = segment.toPoint;
    priceController.text = segment.price > 0 ? segment.price.toStringAsFixed(2) : '';
    currentSegmentVehicleType.value = segment.vehicleType;

    final vehicle = segment.vehicle;
    if (vehicle != null) {
      brandController.text = vehicle.brand;
      modelController.text = vehicle.model;
      plateController.text = vehicle.plate;
    } else if (editingTripId == null &&
        (_savedBrand.isNotEmpty || _savedModel.isNotEmpty || _savedPlate.isNotEmpty)) {
      brandController.text = _savedBrand;
      modelController.text = _savedModel;
      plateController.text = _savedPlate;
    } else {
      brandController.clear();
      modelController.clear();
      plateController.clear();
    }

    operatorNameController.text = segment.operatorName ?? '';
    _addListeners();
  }

  void updateCurrentSegment() {
    final currentIndex = currentEditingSegmentIndex.value;
    if (currentIndex == null || currentIndex >= segments.length) return;

    final raw = priceController.text
        .trim()
        .replaceAll(',', '.')
        .replaceAll(' ', '')
        .replaceAll('\$', '')
        .replaceAll('€', '');
    final price = double.tryParse(raw) ?? 0.0;

    VehicleInfo? vehicle;
    if (currentSegmentVehicleType.value == 'Car' ||
        currentSegmentVehicleType.value == 'Van' ||
        currentSegmentVehicleType.value == 'SUV') {
      vehicle = VehicleInfo(
        brand: brandController.text.trim(),
        model: modelController.text.trim(),
        plate: plateController.text.trim(),
      );
    }

    final updated = TripSegment(
      id: segments[currentIndex].id,
      vehicleType: currentSegmentVehicleType.value,
      fromPoint: fromPointController.text.trim(),
      toPoint: toPointController.text.trim(),
      fromCity: fromCityController.text.trim(),
      toCity: toCityController.text.trim(),
      price: price,
      vehicle: vehicle,
      operatorName: operatorNameController.text.trim().isNotEmpty
          ? operatorNameController.text.trim()
          : null,
    );
    segments[currentIndex] = updated;
  }

  String getDepartureLabel(String v) => v == 'Ferry' ? 'departure_port'.tr : 'pickup_point'.tr;
  String getArrivalLabel(String v) => v == 'Ferry' ? 'arrival_port'.tr : 'dropoff_point'.tr;

  Future<void> selectDateTime(BuildContext context) async {
    final d = await showDatePicker(
      context: context,
      firstDate: DateTime.now(),
      lastDate: DateTime(2100),
      initialDate: dateTime.value ?? DateTime.now(),
    );
    if (d == null) return;
    final t = await showTimePicker(context: context, initialTime: TimeOfDay.now());
    if (t == null) return;
    dateTime.value = DateTime(d.year, d.month, d.day, t.hour, t.minute);
  }

  void incrementSeats() => seatsAvailable.value++;
  void decrementSeats() {
    if (seatsAvailable.value > 1) seatsAvailable.value--;
  }

  void selectPayment(String m) => paymentMethod.value = m;

  void selectVehicleTypeForCurrentSegment(String type) {
    currentSegmentVehicleType.value = type;
    if (type == 'Car' || type == 'Van' || type == 'SUV') {
      _prefillVehicleFieldsIfEmpty();
    }
    updateCurrentSegment();
  }

  bool validateSegments() {
    if (segments.isEmpty) {
      Get.snackbar('error'.tr, 'add_at_least_one_segment'.tr);
      return false;
    }
    updateCurrentSegment();
    for (int i = 0; i < segments.length; i++) {
      final s = segments[i];
      if (s.vehicleType.isEmpty) {
        Get.snackbar('error'.tr, '${'select_vehicle_type_for_segment'.tr} ${i + 1}');
        return false;
      }
      if (s.fromPoint.isEmpty || s.toPoint.isEmpty) {
        Get.snackbar('error'.tr, '${'fill_all_points_for_segment'.tr} ${i + 1}');
        return false;
      }
      if (s.fromCity.isEmpty || s.toCity.isEmpty) {
        Get.snackbar('error'.tr, '${'fill_all_cities_for_segment'.tr} ${i + 1}');
        return false;
      }
      if (s.price <= 0) {
        Get.snackbar('error'.tr, '${'enter_valid_price_for_segment'.tr} ${i + 1}');
        return false;
      }
    }
    return true;
  }

  Future<void> onPreviewPressed() async {
    updateCurrentSegment();
    if (segments.isEmpty) {
      Get.snackbar('error'.tr, 'add_at_least_one_segment'.tr);
      return;
    }
    if (!validateSegments()) return;
    if (dateTime.value == null) {
      Get.snackbar('error'.tr, 'select_trip_date_time'.tr);
      return;
    }

    await _saveDriverVehicleInfo();

    final totalPrice = segments.fold(0.0, (sum, s) => sum + s.price);
    final trip = TripModel(
      id: editingTripId ?? '',
      driverId: _auth.currentUser?.uid ?? '',
      fromCity: segments.isNotEmpty ? segments.first.fromCity : '',
      destinationCity: segments.isNotEmpty ? segments.last.toCity : '',
      segments: segments.toList(),
      dateTime: dateTime.value ?? DateTime.now(),
      seatsAvailable: seatsAvailable.value,
      totalSeats: seatsAvailable.value,
      totalPrice: totalPrice,
      acceptedPaymentMethods: [
        paymentMethod.value == 'Credit Card' ? 'stripe_card' : 'cash'
      ],
      rating: 0.0,
      status: 'draft',
      createdAt: Timestamp.now(),
    );
    Get.toNamed(Routes.TRIP_PREVIEW, arguments: trip);
  }

  Future<void> saveDirectEdit() async {
    try {
      updateCurrentSegment();
      isLoading.value = true;

      if (segments.isEmpty) {
        Get.snackbar('Erreur', 'Aucun segment',
            backgroundColor: Colors.red, colorText: Colors.white);
        return;
      }
      if (!validateSegments()) return;

      await _saveDriverVehicleInfo();

      final totalPrice = segments.fold(0.0, (sum, s) => sum + s.price);
      final currentId = editingTripId;

      if (currentId != null && currentId.isNotEmpty) {
        await _firestore.collection('trips').doc(currentId).update({
          'totalPrice': totalPrice,
          'segments': segments.map((s) => s.toJson()).toList(),
          'updatedAt': Timestamp.now(),
        });
        Get.snackbar(
          'Succès',
          'Trajet mis à jour : ${totalPrice.toStringAsFixed(2)}',
          backgroundColor: Colors.green,
          colorText: Colors.white,
        );
      } else {
        if (dateTime.value == null) {
          Get.snackbar('error'.tr, 'select_trip_date_time'.tr);
          return;
        }
        final trip = TripModel(
          id: '',
          driverId: _auth.currentUser?.uid ?? '',
          fromCity: segments.first.fromCity,
          destinationCity: segments.last.toCity,
          segments: segments.toList(),
          dateTime: dateTime.value ?? DateTime.now(),
          seatsAvailable: seatsAvailable.value,
          totalSeats: seatsAvailable.value,
          totalPrice: totalPrice,
          acceptedPaymentMethods: [
            paymentMethod.value == 'Credit Card' ? 'stripe_card' : 'cash'
          ],
          rating: 0.0,
          status: 'active',
          createdAt: Timestamp.now(),
        );
        await _firestore.collection('trips').add(trip.toJson());
        Get.snackbar(
          'Succès',
          'Trajet enregistré',
          backgroundColor: Colors.green,
          colorText: Colors.white,
        );
      }

      await Future.delayed(const Duration(milliseconds: 600));
      Get.offAllNamed(Routes.HOME);
    } catch (e, stack) {
      print('SAVE ERROR: $e');
      print(stack);
      Get.snackbar(
        'Erreur',
        e.toString(),
        backgroundColor: Colors.red,
        colorText: Colors.white,
        duration: const Duration(seconds: 6),
      );
    } finally {
      isLoading.value = false;
    }
  }

  @override
  void onClose() {
    fromCityController.dispose();
    toCityController.dispose();
    fromPointController.dispose();
    toPointController.dispose();
    priceController.dispose();
    brandController.dispose();
    modelController.dispose();
    plateController.dispose();
    operatorNameController.dispose();
    super.onClose();
  }
}
