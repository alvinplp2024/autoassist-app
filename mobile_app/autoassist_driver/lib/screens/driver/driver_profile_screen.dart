import 'package:flutter/material.dart';
import '../../constants/colors.dart';
import '../../services/profile_service.dart';

class DriverProfileScreen extends StatefulWidget {
  const DriverProfileScreen({super.key});

  @override
  State<DriverProfileScreen> createState() => _DriverProfileScreenState();
}

class _DriverProfileScreenState extends State<DriverProfileScreen> {
  bool _isLoading = true;
  bool _isSaving = false;

  final _formKey = GlobalKey<FormState>();
  final TextEditingController _nameCtrl = TextEditingController();
  final TextEditingController _phoneCtrl = TextEditingController();
  final TextEditingController _licenseCtrl = TextEditingController();
  final TextEditingController _vehicleMakeCtrl = TextEditingController();
  final TextEditingController _vehicleModelCtrl = TextEditingController();
  final TextEditingController _vehicleYearCtrl = TextEditingController();
  final TextEditingController _vehiclePlateCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  Future<void> _loadProfile() async {
    try {
      final response = await ProfileService.fetchProfile();
      print("Profile response: $response"); // debug check
      final data = response?['data']; // ✅ crucial step
      if (data != null) {
        setState(() {
          _isLoading = false;
          _nameCtrl.text = data?['full_name'] ?? '';
          _phoneCtrl.text = data?['phone'] ?? '';
          _licenseCtrl.text = data?['license_number'] ?? '';
          _vehicleMakeCtrl.text = data?['vehicle_make'] ?? '';
          _vehicleModelCtrl.text = data?['vehicle_model'] ?? '';
          _vehicleYearCtrl.text = data?['vehicle_year']?.toString() ?? '';
          _vehiclePlateCtrl.text = data?['vehicle_plate'] ?? '';
        });
      }
    } catch (e) {
      setState(() => _isLoading = false);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Failed to load profile: $e')));
    }
  }

  Future<void> _saveProfile() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isSaving = true);

    final updateData = {
      'full_name': _nameCtrl.text.trim(),
      'phone': _phoneCtrl.text.trim(),
      'license_number': _licenseCtrl.text.trim(),
      'vehicle_make': _vehicleMakeCtrl.text.trim(),
      'vehicle_model': _vehicleModelCtrl.text.trim(),
      'vehicle_year': int.tryParse(_vehicleYearCtrl.text) ?? 0,
      'vehicle_plate': _vehiclePlateCtrl.text.trim(),
    };

    try {
      final success = await ProfileService.updateProfile(updateData);
      if (success) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Profile updated successfully')),
          );
        }
      } else {
        throw Exception('Failed to update profile');
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Error: $e')));
      }
    } finally {
      setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('My Profile'),
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Form(
                key: _formKey,
                child: Column(
                  children: [
                    const CircleAvatar(
                      radius: 45,
                      backgroundImage: AssetImage('assets/images/avatar.png'),
                    ),
                    const SizedBox(height: 16),
                    _buildTextField(_nameCtrl, 'Full Name'),
                    _buildTextField(
                      _phoneCtrl,
                      'Phone Number',
                      keyboard: TextInputType.phone,
                    ),
                    _buildTextField(_licenseCtrl, 'License Number'),
                    _buildTextField(_vehicleMakeCtrl, 'Vehicle Make'),
                    _buildTextField(_vehicleModelCtrl, 'Vehicle Model'),
                    _buildTextField(
                      _vehicleYearCtrl,
                      'Vehicle Year',
                      keyboard: TextInputType.number,
                    ),
                    _buildTextField(_vehiclePlateCtrl, 'Vehicle Plate'),
                    const SizedBox(height: 24),
                    ElevatedButton(
                      onPressed: _isSaving ? null : _saveProfile,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color.fromARGB(255, 89, 95, 99),
                        minimumSize: const Size(double.infinity, 48),
                        foregroundColor: Colors.white,
                      ),
                      child: _isSaving
                          ? const CircularProgressIndicator(color: Colors.white)
                          : const Text('Save Changes'),
                    ),
                  ],
                ),
              ),
            ),
    );
  }

  Widget _buildTextField(
    TextEditingController controller,
    String label, {
    TextInputType keyboard = TextInputType.text,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: TextFormField(
        controller: controller,
        keyboardType: keyboard,
        decoration: InputDecoration(
          labelText: label,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
        ),
        validator: (value) =>
            value == null || value.isEmpty ? 'Please enter $label' : null,
      ),
    );
  }
}
