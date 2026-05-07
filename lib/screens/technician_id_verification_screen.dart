import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../models/app_user.dart';
import '../services/auth_service.dart';
import '../services/role_service.dart';
import 'pending_approval_screen.dart';

class TechnicianIdVerificationScreen extends StatefulWidget {
  const TechnicianIdVerificationScreen({super.key, required this.user});

  final AppUser user;

  @override
  State<TechnicianIdVerificationScreen> createState() =>
      _TechnicianIdVerificationScreenState();
}

class _TechnicianIdVerificationScreenState
    extends State<TechnicianIdVerificationScreen> {
  final _authService = AuthService();
  final _picker = ImagePicker();

  Uint8List? _pickedBytes;
  bool _pickingImage = false;
  bool _submitting = false;

  Uint8List? get _currentPreviewBytes =>
      _pickedBytes ?? widget.user.idCardImageBytes;

  Future<void> _pickImage(ImageSource source) async {
    setState(() => _pickingImage = true);

    try {
      final file = await _picker.pickImage(
        source: source,
        imageQuality: 55,
        maxWidth: 1100,
        preferredCameraDevice: CameraDevice.rear,
      );

      if (file == null) return;

      final bytes = await file.readAsBytes();
      if (!mounted) return;

      setState(() => _pickedBytes = bytes);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Unable to get ID photo: $e')));
    } finally {
      if (mounted) setState(() => _pickingImage = false);
    }
  }

  Future<void> _submit() async {
    final bytes = _currentPreviewBytes;
    if (bytes == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please take or upload a photo of the ID card first.'),
        ),
      );
      return;
    }

    setState(() => _submitting = true);

    try {
      await _authService.submitTechnicianIdCard(base64Encode(bytes));
      await RoleService.instance.init();

      final uid = _authService.currentUid;
      final refreshedUser = uid == null
          ? widget.user
          : await _authService.getAppUser(uid);

      if (!mounted) return;
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) =>
              PendingApprovalScreen(user: refreshedUser ?? widget.user),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(e.toString())));
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final alreadySubmitted = widget.user.hasSubmittedIdCard;

    return Scaffold(
      appBar: AppBar(title: const Text('Verify Technician ID')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      theme.colorScheme.primary,
                      theme.colorScheme.secondary,
                    ],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.badge_rounded,
                      color: Colors.white,
                      size: 34,
                    ),
                    const SizedBox(height: 14),
                    Text(
                      'Technician identity check',
                      style: theme.textTheme.titleLarge?.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Take a clear photo of your national identity card. Your technician account will stay inactive until the admin checks this ID.',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: Colors.white.withValues(alpha: 0.9),
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFF3E6),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: const Color(0xFFFF7A00).withValues(alpha: 0.25),
                  ),
                ),
                child: const Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.info_outline_rounded,
                      color: Color(0xFFFF7A00),
                      size: 20,
                    ),
                    SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Make sure the full card is visible, readable, and captured in good light.',
                        style: TextStyle(height: 1.4),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              Text(
                alreadySubmitted && _pickedBytes == null
                    ? 'Submitted ID Preview'
                    : 'ID Card Photo',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 12),
              Container(
                height: 220,
                decoration: BoxDecoration(
                  color: theme.colorScheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: theme.colorScheme.outlineVariant),
                ),
                clipBehavior: Clip.antiAlias,
                child: _currentPreviewBytes == null
                    ? Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.credit_card_rounded,
                              size: 48,
                              color: theme.colorScheme.outline,
                            ),
                            const SizedBox(height: 12),
                            Text(
                              'No ID photo selected yet',
                              style: theme.textTheme.bodyLarge?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      )
                    : Image.memory(
                        _currentPreviewBytes!,
                        fit: BoxFit.cover,
                        width: double.infinity,
                        height: double.infinity,
                      ),
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _pickingImage
                          ? null
                          : () => _pickImage(ImageSource.camera),
                      icon: const Icon(Icons.camera_alt_outlined),
                      label: const Text('Take Photo'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _pickingImage
                          ? null
                          : () => _pickImage(ImageSource.gallery),
                      icon: const Icon(Icons.upload_file_outlined),
                      label: const Text('Upload Photo'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: _submitting || _pickingImage ? null : _submit,
                  icon: _submitting
                      ? const SizedBox(
                          height: 18,
                          width: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.verified_user_outlined),
                  label: Text(
                    alreadySubmitted && _pickedBytes == null
                        ? 'Keep This Submission'
                        : 'Submit ID for Review',
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
