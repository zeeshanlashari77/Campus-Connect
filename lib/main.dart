import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';
import 'package:sqflite_common_ffi_web/sqflite_ffi_web.dart';
import 'package:sqflite/sqflite.dart' show databaseFactory;

import 'database/database_helper.dart';
import 'models/lost_found_item.dart';
import 'models/item_claim.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  if (kIsWeb) {
    databaseFactory = databaseFactoryFfiWeb;
  }

  runApp(const CampusApp());
}

// COLORS
const dark = Color(0xFF102F35);
const teal = Color(0xFF13A89E);
const mint = Color(0xFFE4F7F2);
const purple = Color(0xFF7065D8);
const bg = Color(0xFFF3F6FA);

const categories = [
  'Electronics',
  'Documents',
  'Accessories',
  'Personal Items',
  'Other',
];

class CampusApp extends StatelessWidget {
  const CampusApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Campus Connect',
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: bg,
        colorScheme: ColorScheme.fromSeed(seedColor: teal),
        fontFamily: 'Roboto',
      ),
      home: const MainNavigationScreen(),
    );
  }
}

class MainNavigationScreen extends StatefulWidget {
  const MainNavigationScreen({super.key});

  @override
  State<MainNavigationScreen> createState() => _MainNavigationScreenState();
}

class _MainNavigationScreenState extends State<MainNavigationScreen> {
  int currentIndex = 0;

  List<LostFoundItem> items = [];
  List<ItemClaim> claims = [];

  bool isLoading = true;

  String searchText = '';
  String statusFilter = 'All';
  String categoryFilter = 'All';

  @override
  void initState() {
    super.initState();
    initializeApp();
  }

  // INITIALIZE APP AND LOAD DEMO DATA IF DATABASE IS EMPTY
  Future<void> initializeApp() async {
    try {
      // Demo reports are added only if the database has no reports.
      await DatabaseHelper.instance.seedDemoItemsIfEmpty();

      // Load existing reports and claims.
      final loadedItems = await DatabaseHelper.instance.getItems();
      final loadedClaims = await DatabaseHelper.instance.getClaims();

      if (!mounted) return;

      setState(() {
        items = loadedItems;
        claims = loadedClaims;
        isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        isLoading = false;
      });

      showMessage('Could not initialize app: $e');
    }
  }

  // LOAD DATABASE ITEMS
  Future<void> loadItems() async {
    try {
      final result = await DatabaseHelper.instance.getItems();

      if (!mounted) return;

      setState(() {
        items = result;
        isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() => isLoading = false);
      showMessage('Could not load reports: $e');
    }
  }

  // LOAD CLAIMS
  Future<void> loadClaims() async {
    try {
      final result = await DatabaseHelper.instance.getClaims();

      if (!mounted) return;

      setState(() {
        claims = result;
      });
    } catch (e) {
      showMessage('Could not load claims: $e');
    }
  }

  // SUBMIT CLAIM
  Future<void> submitClaim(ItemClaim claim) async {
    try {
      await DatabaseHelper.instance.insertClaim(claim);
      await loadClaims();
      showMessage('Your claim has been submitted successfully!');
    } catch (e) {
      showMessage('Could not submit claim: $e');
    }
  }

  // UPDATE CLAIM STATUS
  Future<void> changeClaimStatus(ItemClaim claim, String status) async {
    try {
      await DatabaseHelper.instance.updateClaimStatus(claim.id!, status);

      await loadClaims();
      showMessage('Claim marked as $status.');
    } catch (e) {
      showMessage('Could not update claim: $e');
    }
  }

  // DELETE CLAIM
  Future<void> deleteClaim(ItemClaim claim) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Claim?'),
        content: const Text('Are you sure you want to delete this claim?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    try {
      await DatabaseHelper.instance.deleteClaim(claim.id!);
      await loadClaims();
      showMessage('Claim deleted.');
    } catch (e) {
      showMessage('Could not delete claim: $e');
    }
  }

  // SNACKBAR
  void showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        behavior: SnackBarBehavior.floating,
        backgroundColor: dark,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  // SEARCH AND FILTER
  List<LostFoundItem> get filteredItems {
    return items.where((item) {
      final search = searchText.toLowerCase();

      final matchesSearch =
          item.name.toLowerCase().contains(search) ||
          item.place.toLowerCase().contains(search) ||
          item.description.toLowerCase().contains(search);

      final matchesStatus = statusFilter == 'All' || item.type == statusFilter;

      final matchesCategory =
          categoryFilter == 'All' || item.category == categoryFilter;

      return matchesSearch && matchesStatus && matchesCategory;
    }).toList();
  }

  List<LostFoundItem> get savedItems =>
      items.where((item) => item.isSaved).toList();

  int get pendingClaims =>
      claims.where((claim) => claim.status == 'Pending').length;

  int get approvedClaims =>
      claims.where((claim) => claim.status == 'Approved').length;

  int get rejectedClaims =>
      claims.where((claim) => claim.status == 'Rejected').length;

  // ADD ITEM
  Future<void> addItem(
    String name,
    String place,
    String type,
    String category,
    String description,
    String imageData,
  ) async {
    try {
      await DatabaseHelper.instance.insertItem(
        LostFoundItem(
          name: name,
          place: place,
          type: type,
          category: category,
          description: description,
          imageData: imageData,
          time: 'Just now',
        ),
      );

      await loadItems();
      showMessage('Report added successfully!');
    } catch (e) {
      showMessage('Could not add report: $e');
    }
  }

  // UPDATE ITEM
  Future<void> updateItem(
    LostFoundItem oldItem,
    String name,
    String place,
    String type,
    String category,
    String description,
    String imageData,
  ) async {
    try {
      await DatabaseHelper.instance.updateItem(
        LostFoundItem(
          id: oldItem.id,
          name: name,
          place: place,
          type: type,
          category: category,
          time: oldItem.time,
          isSaved: oldItem.isSaved,
          description: description,
          imageData: imageData,
        ),
      );

      await loadItems();
      showMessage('Report updated successfully!');
    } catch (e) {
      showMessage('Could not update report: $e');
    }
  }

  // SAVE / UNSAVE ITEM
  Future<void> toggleSaved(LostFoundItem item) async {
    try {
      await DatabaseHelper.instance.updateItem(
        LostFoundItem(
          id: item.id,
          name: item.name,
          place: item.place,
          type: item.type,
          category: item.category,
          time: item.time,
          isSaved: !item.isSaved,
          description: item.description,
          imageData: item.imageData,
        ),
      );

      await loadItems();

      showMessage(item.isSaved ? 'Removed from Saved' : 'Added to Saved!');
    } catch (e) {
      showMessage('Could not update bookmark: $e');
    }
  }

  // DELETE ITEM
  Future<void> deleteItem(LostFoundItem item) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Report?'),
        content: const Text('Are you sure you want to delete this report?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    try {
      await DatabaseHelper.instance.deleteItem(item.id!);
      await loadItems();
      await loadClaims();
      showMessage('Report deleted.');
    } catch (e) {
      showMessage('Could not delete report: $e');
    }
  }

  // CATEGORY ICONS
  IconData categoryIcon(String category) {
    switch (category) {
      case 'Electronics':
        return Icons.devices_rounded;
      case 'Documents':
        return Icons.description_rounded;
      case 'Accessories':
        return Icons.watch_rounded;
      case 'Personal Items':
        return Icons.backpack_rounded;
      default:
        return Icons.inventory_2_rounded;
    }
  }

  // ITEM IMAGE
  Widget itemImage(
    String imageData, {
    double height = 100,
    double width = 100,
    double radius = 15,
  }) {
    Widget content;

    if (imageData.isEmpty) {
      content = Container(
        height: height,
        width: width,
        color: mint,
        child: const Icon(Icons.image_outlined, color: teal, size: 35),
      );
    } else {
      try {
        content = Image.memory(
          base64Decode(imageData),
          height: height,
          width: width,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => Container(
            height: height,
            width: width,
            color: mint,
            child: const Icon(Icons.broken_image, color: teal),
          ),
        );
      } catch (_) {
        content = Container(
          height: height,
          width: width,
          color: mint,
          child: const Icon(Icons.broken_image, color: teal),
        );
      }
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: content,
    );
  }

  // ADD / EDIT REPORT FORM
  void openReportForm({
    LostFoundItem? existingItem,
    String initialType = 'Lost',
  }) {
    final nameController = TextEditingController(
      text: existingItem?.name ?? '',
    );

    final placeController = TextEditingController(
      text: existingItem?.place ?? '',
    );

    final descriptionController = TextEditingController(
      text: existingItem?.description ?? '',
    );

    String selectedType = existingItem?.type ?? initialType;
    String selectedCategory = existingItem?.category ?? 'Other';
    String imageData = existingItem?.imageData ?? '';

    bool pickingImage = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            Future<void> pickImage() async {
              try {
                setSheetState(() => pickingImage = true);

                final XFile? pickedFile = await ImagePicker().pickImage(
                  source: ImageSource.gallery,
                  imageQuality: 70,
                  maxWidth: 1200,
                );

                if (pickedFile != null) {
                  final Uint8List bytes = await pickedFile.readAsBytes();

                  if (bytes.length > 4 * 1024 * 1024) {
                    showMessage('Please choose an image smaller than 4 MB.');
                  } else {
                    setSheetState(() {
                      imageData = base64Encode(bytes);
                    });
                  }
                }
              } catch (e) {
                showMessage('Could not select image: $e');
              } finally {
                setSheetState(() => pickingImage = false);
              }
            }

            return Padding(
              padding: EdgeInsets.fromLTRB(
                22,
                25,
                22,
                MediaQuery.of(context).viewInsets.bottom + 25,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        height: 5,
                        width: 45,
                        margin: const EdgeInsets.only(bottom: 20),
                        decoration: BoxDecoration(
                          color: Colors.grey.shade300,
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),
                    Text(
                      existingItem == null ? 'Create a Report' : 'Edit Report',
                      style: const TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                        color: dark,
                      ),
                    ),
                    const SizedBox(height: 7),
                    const Text(
                      'Share the details with your campus community.',
                      style: TextStyle(color: Colors.grey),
                    ),
                    const SizedBox(height: 22),
                    const Text(
                      'Item Photo',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: dark,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Center(
                      child: Stack(
                        children: [
                          itemImage(
                            imageData,
                            height: 155,
                            width: 190,
                            radius: 18,
                          ),
                          Positioned(
                            right: 7,
                            bottom: 7,
                            child: IconButton.filled(
                              style: IconButton.styleFrom(
                                backgroundColor: teal,
                                foregroundColor: Colors.white,
                              ),
                              onPressed: pickingImage ? null : pickImage,
                              icon: pickingImage
                                  ? const SizedBox(
                                      height: 18,
                                      width: 18,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: Colors.white,
                                      ),
                                    )
                                  : const Icon(Icons.camera_alt),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    Center(
                      child: TextButton.icon(
                        onPressed: pickingImage ? null : pickImage,
                        icon: const Icon(Icons.upload_file),
                        label: const Text('Choose Photo'),
                      ),
                    ),
                    if (imageData.isNotEmpty)
                      Center(
                        child: TextButton(
                          onPressed: () {
                            setSheetState(() => imageData = '');
                          },
                          child: const Text(
                            'Remove Photo',
                            style: TextStyle(color: Colors.red),
                          ),
                        ),
                      ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: nameController,
                      decoration: InputDecoration(
                        labelText: 'Item Name',
                        hintText: 'e.g. Samsung Headphones',
                        prefixIcon: const Icon(Icons.inventory_2_outlined),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                    ),
                    const SizedBox(height: 15),
                    TextField(
                      controller: placeController,
                      decoration: InputDecoration(
                        labelText: 'Location',
                        hintText: 'e.g. Library, Cafeteria',
                        prefixIcon: const Icon(Icons.location_on_outlined),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                    ),
                    const SizedBox(height: 15),
                    TextField(
                      controller: descriptionController,
                      maxLines: 3,
                      maxLength: 250,
                      decoration: InputDecoration(
                        labelText: 'Description',
                        hintText: 'Add color, brand or other details...',
                        prefixIcon: const Icon(Icons.notes_rounded),
                        alignLabelWithHint: true,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      initialValue: selectedCategory,
                      decoration: InputDecoration(
                        labelText: 'Category',
                        prefixIcon: const Icon(Icons.category_outlined),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      items: categories.map((category) {
                        return DropdownMenuItem(
                          value: category,
                          child: Text(category),
                        );
                      }).toList(),
                      onChanged: (value) {
                        if (value != null) {
                          setSheetState(() {
                            selectedCategory = value;
                          });
                        }
                      },
                    ),
                    const SizedBox(height: 20),
                    const Text(
                      'Report Type',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: dark,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: typeChoice(
                            'Lost',
                            selectedType,
                            () => setSheetState(() => selectedType = 'Lost'),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: typeChoice(
                            'Found',
                            selectedType,
                            () => setSheetState(() => selectedType = 'Found'),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 23),
                    SizedBox(
                      width: double.infinity,
                      height: 52,
                      child: FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: teal,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        onPressed: pickingImage
                            ? null
                            : () async {
                                final name = nameController.text.trim();
                                final place = placeController.text.trim();
                                final description = descriptionController.text
                                    .trim();

                                if (name.isEmpty || place.isEmpty) {
                                  showMessage(
                                    'Please enter the item name and location.',
                                  );
                                  return;
                                }

                                Navigator.pop(sheetContext);

                                if (existingItem == null) {
                                  await addItem(
                                    name,
                                    place,
                                    selectedType,
                                    selectedCategory,
                                    description,
                                    imageData,
                                  );
                                } else {
                                  await updateItem(
                                    existingItem,
                                    name,
                                    place,
                                    selectedType,
                                    selectedCategory,
                                    description,
                                    imageData,
                                  );
                                }
                              },
                        child: Text(
                          existingItem == null
                              ? 'Publish Report'
                              : 'Save Changes',
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    ).whenComplete(() {
      nameController.dispose();
      placeController.dispose();
      descriptionController.dispose();
    });
  }

  // CLAIM FORM
  void openClaimForm(LostFoundItem item) {
    final nameController = TextEditingController();
    final studentIdController = TextEditingController();
    final emailController = TextEditingController();
    final contactController = TextEditingController();
    final reasonController = TextEditingController();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (sheetContext) {
        return Padding(
          padding: EdgeInsets.fromLTRB(
            22,
            25,
            22,
            MediaQuery.of(sheetContext).viewInsets.bottom + 25,
          ),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Center(
                  child: Container(
                    height: 5,
                    width: 45,
                    decoration: BoxDecoration(
                      color: Colors.grey.shade300,
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                const Text(
                  'Claim This Item',
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    color: dark,
                  ),
                ),
                const SizedBox(height: 7),
                Text(
                  'Item: ${item.name}',
                  style: const TextStyle(
                    color: teal,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 20),
                TextField(
                  controller: nameController,
                  decoration: const InputDecoration(
                    labelText: 'Full Name',
                    prefixIcon: Icon(Icons.person_outline),
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 13),
                TextField(
                  controller: studentIdController,
                  decoration: const InputDecoration(
                    labelText: 'Student ID',
                    prefixIcon: Icon(Icons.badge_outlined),
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 13),
                TextField(
                  controller: emailController,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(
                    labelText: 'Email Address',
                    prefixIcon: Icon(Icons.email_outlined),
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 13),
                TextField(
                  controller: contactController,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(
                    labelText: 'Contact Number',
                    prefixIcon: Icon(Icons.phone_outlined),
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 13),
                TextField(
                  controller: reasonController,
                  maxLines: 3,
                  maxLength: 250,
                  decoration: const InputDecoration(
                    labelText: 'Why are you claiming this item?',
                    alignLabelWithHint: true,
                    prefixIcon: Icon(Icons.notes_rounded),
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 15),
                SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(backgroundColor: teal),
                    onPressed: () async {
                      final name = nameController.text.trim();
                      final studentId = studentIdController.text.trim();
                      final email = emailController.text.trim();
                      final contact = contactController.text.trim();
                      final reason = reasonController.text.trim();

                      if (name.isEmpty ||
                          studentId.isEmpty ||
                          email.isEmpty ||
                          contact.isEmpty ||
                          reason.isEmpty) {
                        showMessage('Please complete all fields.');
                        return;
                      }

                      if (!email.contains('@') || !email.contains('.')) {
                        showMessage('Please enter a valid email address.');
                        return;
                      }

                      if (item.id == null) {
                        showMessage('This item cannot be claimed.');
                        return;
                      }

                      final claim = ItemClaim(
                        itemId: item.id!,
                        itemName: item.name,
                        claimantName: name,
                        studentId: studentId,
                        email: email,
                        contact: contact,
                        reason: reason,
                        createdAt: DateTime.now().toString().substring(0, 16),
                      );

                      Navigator.pop(sheetContext);
                      await submitClaim(claim);
                    },
                    icon: const Icon(Icons.send_rounded),
                    label: const Text(
                      'Submit Claim',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    ).whenComplete(() {
      nameController.dispose();
      studentIdController.dispose();
      emailController.dispose();
      contactController.dispose();
      reasonController.dispose();
    });
  }

  // LOST / FOUND CHOICE
  Widget typeChoice(String type, String selectedType, VoidCallback onTap) {
    final selected = type == selectedType;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(13),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: BoxDecoration(
          color: selected ? mint : Colors.white,
          borderRadius: BorderRadius.circular(13),
          border: Border.all(
            color: selected ? teal : Colors.grey.shade300,
            width: selected ? 1.5 : 1,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              type == 'Lost'
                  ? Icons.search_rounded
                  : Icons.check_circle_outline,
              color: selected ? teal : Colors.grey,
              size: 19,
            ),
            const SizedBox(width: 7),
            Text(
              type,
              style: TextStyle(
                color: selected ? dark : Colors.grey.shade700,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ITEM DETAILS
  void openItemDetails(LostFoundItem item) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (sheetContext) {
        return SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.all(25),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Center(
                  child: itemImage(
                    item.imageData,
                    height: 210,
                    width: double.infinity,
                    radius: 20,
                  ),
                ),
                const SizedBox(height: 20),
                Text(
                  item.name,
                  style: const TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    color: dark,
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  children: [
                    smallTag(item.category, mint, dark),
                    smallTag(
                      item.type,
                      item.type == 'Lost'
                          ? const Color(0xFFFFE8E5)
                          : const Color(0xFFE1F5E8),
                      item.type == 'Lost'
                          ? Colors.red.shade700
                          : Colors.green.shade700,
                    ),
                  ],
                ),
                const SizedBox(height: 22),
                detailRow(Icons.location_on_outlined, 'Location', item.place),
                detailRow(Icons.access_time, 'Reported', item.time),
                const SizedBox(height: 12),
                const Text(
                  'Description',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                    color: dark,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  item.description.isEmpty
                      ? 'No description provided.'
                      : item.description,
                  style: const TextStyle(color: Colors.black54, height: 1.5),
                ),

                // CLAIM BUTTON FOR FOUND ITEMS
                if (item.type == 'Found') ...[
                  const SizedBox(height: 22),
                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: teal,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      onPressed: () {
                        Navigator.pop(sheetContext);
                        openClaimForm(item);
                      },
                      icon: const Icon(Icons.assignment_turned_in_outlined),
                      label: const Text(
                        'Claim This Item',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
                ],

                const SizedBox(height: 24),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () {
                          Navigator.pop(sheetContext);
                          openReportForm(existingItem: item);
                        },
                        icon: const Icon(Icons.edit_outlined),
                        label: const Text('Edit'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: Colors.red.shade600,
                        ),
                        onPressed: () {
                          Navigator.pop(sheetContext);
                          deleteItem(item);
                        },
                        icon: const Icon(Icons.delete_outline),
                        label: const Text('Delete'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget detailRow(IconData icon, String title, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 9),
      child: Row(
        children: [
          Icon(icon, color: teal),
          const SizedBox(width: 12),
          Text('$title: ', style: const TextStyle(fontWeight: FontWeight.bold)),
          Expanded(child: Text(value)),
        ],
      ),
    );
  }

  // SEARCH
  Widget searchBar() {
    return TextField(
      onChanged: (value) {
        setState(() => searchText = value);
      },
      decoration: InputDecoration(
        hintText: 'Search items or locations...',
        prefixIcon: const Icon(Icons.search, color: teal),
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(vertical: 16),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide.none,
        ),
      ),
    );
  }

  // STATUS FILTERS
  Widget statusFilters() {
    return Wrap(
      spacing: 9,
      children: ['All', 'Lost', 'Found'].map((status) {
        return ChoiceChip(
          label: Text(status),
          selected: statusFilter == status,
          selectedColor: mint,
          onSelected: (_) {
            setState(() => statusFilter = status);
          },
        );
      }).toList(),
    );
  }

  // CATEGORY FILTER
  Widget categoryFilterDropdown() {
    return DropdownButtonFormField<String>(
      initialValue: categoryFilter,
      decoration: InputDecoration(
        labelText: 'Category',
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
      ),
      items: ['All', ...categories].map((category) {
        return DropdownMenuItem(value: category, child: Text(category));
      }).toList(),
      onChanged: (value) {
        setState(() => categoryFilter = value ?? 'All');
      },
    );
  }

  // ITEM CARD
  Widget itemCard(LostFoundItem item) {
    return Container(
      margin: const EdgeInsets.only(bottom: 13),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(19),
        border: Border.all(color: Colors.grey.shade100),
        boxShadow: [
          BoxShadow(
            color: dark.withValues(alpha: 0.035),
            blurRadius: 12,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(19),
        onTap: () => openItemDetails(item),
        child: Padding(
          padding: const EdgeInsets.all(13),
          child: Row(
            children: [
              itemImage(item.imageData, height: 75, width: 75, radius: 14),
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: dark,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Row(
                      children: [
                        const Icon(
                          Icons.location_on_outlined,
                          color: Colors.grey,
                          size: 14,
                        ),
                        const SizedBox(width: 3),
                        Expanded(
                          child: Text(
                            item.place,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.grey,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 5,
                      runSpacing: 5,
                      children: [
                        smallTag(item.category, mint, dark),
                        smallTag(
                          item.type,
                          item.type == 'Lost'
                              ? const Color(0xFFFFE8E5)
                              : const Color(0xFFE1F5E8),
                          item.type == 'Lost'
                              ? Colors.red.shade700
                              : Colors.green.shade700,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              Column(
                children: [
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    onPressed: () => toggleSaved(item),
                    icon: Icon(
                      item.isSaved
                          ? Icons.bookmark_rounded
                          : Icons.bookmark_border_rounded,
                      color: item.isSaved ? purple : Colors.grey,
                    ),
                  ),
                  PopupMenuButton<String>(
                    padding: EdgeInsets.zero,
                    onSelected: (value) {
                      if (value == 'edit') {
                        openReportForm(existingItem: item);
                      } else if (value == 'delete') {
                        deleteItem(item);
                      }
                    },
                    itemBuilder: (context) => const [
                      PopupMenuItem(value: 'edit', child: Text('Edit')),
                      PopupMenuItem(value: 'delete', child: Text('Delete')),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  // SMALL TAG
  Widget smallTag(String text, Color color, Color textColor) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 10,
          color: textColor,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  // EMPTY STATE
  Widget emptyState(String title, String subtitle) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 45),
      child: Column(
        children: [
          Container(
            height: 85,
            width: 85,
            decoration: const BoxDecoration(
              color: mint,
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.inbox_rounded, size: 43, color: teal),
          ),
          const SizedBox(height: 17),
          Text(
            title,
            style: const TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.bold,
              color: dark,
            ),
          ),
          const SizedBox(height: 7),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.grey),
          ),
        ],
      ),
    );
  }

  // NEW CAMPUS HERO BANNER WITH PHOTO
  Widget gradientBanner() {
    return Container(
      height: 255,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(26),
        boxShadow: [
          BoxShadow(
            color: dark.withValues(alpha: 0.15),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(26),
        child: Stack(
          fit: StackFit.expand,
          children: [
            Image.network(
              'https://images.unsplash.com/photo-1562774053-701939374585?w=1200',
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) {
                return Container(
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      colors: [dark, teal, purple],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                  ),
                );
              },
            ),
            Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    dark.withValues(alpha: 0.93),
                    dark.withValues(alpha: 0.55),
                    Colors.transparent,
                  ],
                  begin: Alignment.bottomLeft,
                  end: Alignment.topRight,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(23),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      color: teal,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: const Text(
                      'YOUR CAMPUS COMMUNITY',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        letterSpacing: 1.2,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  const Text(
                    'Lost something?\nLet\'s find it together.',
                    style: TextStyle(
                      fontSize: 27,
                      height: 1.2,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 9),
                  const Text(
                    'Connecting people with their missing belongings.',
                    style: TextStyle(color: Colors.white70, fontSize: 12),
                  ),
                  const SizedBox(height: 17),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: dark,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 12,
                      ),
                    ),
                    onPressed: () => openReportForm(),
                    icon: const Icon(Icons.add_circle_outline),
                    label: const Text(
                      'Report an Item',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // STATISTICS CARD
  Widget statCard(String title, int value, IconData icon, Color color) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 17, horizontal: 7),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(17),
          boxShadow: [
            BoxShadow(
              color: dark.withValues(alpha: 0.035),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          children: [
            Icon(icon, color: color, size: 24),
            const SizedBox(height: 9),
            Text(
              '$value',
              style: const TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.bold,
                color: dark,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 10, color: Colors.grey),
            ),
          ],
        ),
      ),
    );
  }

  // QUICK ACTION CARDS
  Widget quickActionCard(
    String title,
    String subtitle,
    IconData icon,
    Color background,
    Color iconColor,
    VoidCallback onTap,
  ) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(19),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(19),
          border: Border.all(color: Colors.grey.shade100),
          boxShadow: [
            BoxShadow(
              color: dark.withValues(alpha: 0.035),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(11),
              decoration: BoxDecoration(
                color: background,
                borderRadius: BorderRadius.circular(13),
              ),
              child: Icon(icon, color: iconColor, size: 23),
            ),
            const SizedBox(height: 13),
            Text(
              title,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.bold,
                color: dark,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              subtitle,
              style: const TextStyle(fontSize: 10, color: Colors.grey),
            ),
          ],
        ),
      ),
    );
  }

  // HOME PAGE
  Widget homePage() {
    final lost = items.where((item) => item.type == 'Lost').length;
    final found = items.where((item) => item.type == 'Found').length;

    return RefreshIndicator(
      onRefresh: loadItems,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 25),
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'YOUR CAMPUS, CONNECTED',
                      style: TextStyle(
                        fontSize: 10,
                        letterSpacing: 1.5,
                        color: teal,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Welcome Back! 👋',
                      style: TextStyle(
                        fontSize: 25,
                        fontWeight: FontWeight.w800,
                        color: dark,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Let\'s make campus life easier.',
                      style: TextStyle(
                        fontSize: 13,
                        color: Colors.grey.shade600,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.all(13),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(17),
                  boxShadow: [
                    BoxShadow(
                      color: dark.withValues(alpha: 0.06),
                      blurRadius: 12,
                    ),
                  ],
                ),
                child: const Icon(Icons.school_rounded, color: teal, size: 29),
              ),
            ],
          ),
          const SizedBox(height: 22),
          gradientBanner(),
          const SizedBox(height: 27),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Campus Overview',
                style: TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.bold,
                  color: dark,
                ),
              ),
              Text(
                'LIVE ACTIVITY',
                style: TextStyle(
                  fontSize: 9,
                  letterSpacing: 1,
                  color: teal,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              statCard(
                'Total Reports',
                items.length,
                Icons.inventory_2_rounded,
                teal,
              ),
              const SizedBox(width: 9),
              statCard(
                'Lost Items',
                lost,
                Icons.search_rounded,
                Colors.deepOrange,
              ),
              const SizedBox(width: 9),
              statCard(
                'Found Items',
                found,
                Icons.check_circle_rounded,
                Colors.green,
              ),
            ],
          ),
          const SizedBox(height: 28),
          const Text(
            'Quick Actions',
            style: TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.bold,
              color: dark,
            ),
          ),
          const SizedBox(height: 13),
          Row(
            children: [
              Expanded(
                child: quickActionCard(
                  'Report Lost',
                  'Something missing?',
                  Icons.search_rounded,
                  const Color(0xFFFFF0E8),
                  Colors.deepOrange,
                  () => openReportForm(initialType: 'Lost'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: quickActionCard(
                  'Report Found',
                  'Help someone today',
                  Icons.volunteer_activism_rounded,
                  const Color(0xFFE4F7F2),
                  teal,
                  () => openReportForm(initialType: 'Found'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 28),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Browse Categories',
                style: TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.bold,
                  color: dark,
                ),
              ),
              TextButton(
                onPressed: () {
                  setState(() {
                    currentIndex = 1;
                    categoryFilter = 'All';
                  });
                },
                child: const Text('Explore'),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 9,
            runSpacing: 9,
            children: categories.map((category) {
              return InkWell(
                borderRadius: BorderRadius.circular(30),
                onTap: () {
                  setState(() {
                    categoryFilter = category;
                    currentIndex = 1;
                  });
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 13,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(30),
                    border: Border.all(color: Colors.grey.shade200),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(categoryIcon(category), size: 17, color: teal),
                      const SizedBox(width: 7),
                      Text(
                        category,
                        style: const TextStyle(
                          color: dark,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 28),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Recently Reported',
                style: TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.bold,
                  color: dark,
                ),
              ),
              TextButton(
                onPressed: () {
                  setState(() {
                    currentIndex = 1;
                    categoryFilter = 'All';
                  });
                },
                child: const Text('View All'),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (items.isEmpty)
            emptyState(
              'No reports yet',
              'Be the first to report a lost or found item!',
            )
          else
            ...items.reversed.take(4).map(itemCard),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: mint,
              borderRadius: BorderRadius.circular(20),
            ),
            child: const Row(
              children: [
                Icon(Icons.favorite_rounded, color: teal, size: 27),
                SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'A little help goes a long way. Together, we make our campus better!',
                    style: TextStyle(
                      color: dark,
                      fontWeight: FontWeight.w600,
                      height: 1.4,
                      fontSize: 12,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // EXPLORE PAGE
  Widget explorePage() {
    final results = filteredItems;

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        const Text(
          'Explore 🔎',
          style: TextStyle(
            fontSize: 26,
            fontWeight: FontWeight.bold,
            color: dark,
          ),
        ),
        const SizedBox(height: 6),
        const Text(
          'Discover what is lost and found on campus.',
          style: TextStyle(color: Colors.grey),
        ),
        const SizedBox(height: 20),
        searchBar(),
        const SizedBox(height: 18),
        const Text(
          'Report Status',
          style: TextStyle(fontWeight: FontWeight.bold, color: dark),
        ),
        const SizedBox(height: 8),
        statusFilters(),
        const SizedBox(height: 16),
        categoryFilterDropdown(),
        const SizedBox(height: 18),
        Text(
          '${results.length} reports found',
          style: const TextStyle(color: dark, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 12),
        if (results.isEmpty)
          emptyState(
            'No matching reports',
            'Try changing your search or filters.',
          )
        else
          ...results.map(itemCard),
      ],
    );
  }

  // SAVED PAGE
  Widget savedPage() {
    final saved = savedItems;

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        const Text(
          'Your Saved Items 🔖',
          style: TextStyle(
            fontSize: 25,
            fontWeight: FontWeight.bold,
            color: dark,
          ),
        ),
        const SizedBox(height: 7),
        const Text(
          'Your favorite reports, all in one place.',
          style: TextStyle(color: Colors.grey),
        ),
        const SizedBox(height: 22),
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            gradient: const LinearGradient(colors: [purple, teal]),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Row(
            children: [
              const Icon(Icons.bookmark_rounded, color: Colors.white, size: 32),
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Bookmarked Reports',
                      style: TextStyle(color: Colors.white70),
                    ),
                    Text(
                      '${saved.length} saved items',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 21,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 22),
        if (saved.isEmpty)
          emptyState(
            'Nothing saved yet',
            'Tap the bookmark icon on a report to keep it here.',
          )
        else
          ...saved.map(itemCard),
      ],
    );
  }

  // CLAIM STATUS CARD
  Widget claimStatusCard(String title, int count, Color color, IconData icon) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 15, horizontal: 5),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(15),
        ),
        child: Column(
          children: [
            Icon(icon, color: color, size: 23),
            const SizedBox(height: 8),
            Text(
              '$count',
              style: TextStyle(
                fontSize: 21,
                fontWeight: FontWeight.bold,
                color: color,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              title,
              style: const TextStyle(color: Colors.grey, fontSize: 10),
            ),
          ],
        ),
      ),
    );
  }

  // CLAIMS PAGE
  Widget claimsPage() {
    return RefreshIndicator(
      onRefresh: loadClaims,
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const Text(
            'Item Claims 📋',
            style: TextStyle(
              fontSize: 26,
              fontWeight: FontWeight.bold,
              color: dark,
            ),
          ),
          const SizedBox(height: 7),
          const Text(
            'Review requests submitted by campus members.',
            style: TextStyle(color: Colors.grey),
          ),
          const SizedBox(height: 20),
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              gradient: const LinearGradient(colors: [dark, teal]),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.assignment_turned_in_rounded,
                  color: Colors.white,
                  size: 32,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Total Claims',
                        style: TextStyle(color: Colors.white70),
                      ),
                      Text(
                        '${claims.length}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 15),
          Row(
            children: [
              claimStatusCard(
                'Pending',
                pendingClaims,
                Colors.orange,
                Icons.hourglass_top_rounded,
              ),
              const SizedBox(width: 9),
              claimStatusCard(
                'Approved',
                approvedClaims,
                Colors.green,
                Icons.check_circle_outline,
              ),
              const SizedBox(width: 9),
              claimStatusCard(
                'Rejected',
                rejectedClaims,
                Colors.red,
                Icons.cancel_outlined,
              ),
            ],
          ),
          const SizedBox(height: 22),
          if (claims.isEmpty)
            emptyState(
              'No claims yet',
              'Claims submitted for found items will appear here.',
            )
          else
            ...claims.map((claim) {
              final isApproved = claim.status == 'Approved';
              final isRejected = claim.status == 'Rejected';

              final statusColor = isApproved
                  ? Colors.green
                  : isRejected
                  ? Colors.red
                  : Colors.orange;

              return Container(
                margin: const EdgeInsets.only(bottom: 14),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: Colors.grey.shade100),
                  boxShadow: [
                    BoxShadow(
                      color: dark.withValues(alpha: 0.04),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            claim.itemName,
                            style: const TextStyle(
                              color: dark,
                              fontSize: 17,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        smallTag(
                          claim.status,
                          statusColor.withValues(alpha: 0.12),
                          statusColor,
                        ),
                      ],
                    ),
                    const Divider(height: 22),
                    detailRow(
                      Icons.person_outline,
                      'Student',
                      claim.claimantName,
                    ),
                    detailRow(
                      Icons.badge_outlined,
                      'Student ID',
                      claim.studentId,
                    ),
                    detailRow(Icons.email_outlined, 'Email', claim.email),
                    detailRow(Icons.phone_outlined, 'Contact', claim.contact),
                    detailRow(
                      Icons.calendar_today_outlined,
                      'Submitted',
                      claim.createdAt,
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'Reason for Claim',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: dark,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      claim.reason,
                      style: const TextStyle(
                        color: Colors.black54,
                        height: 1.4,
                      ),
                    ),
                    if (claim.status == 'Pending') ...[
                      const SizedBox(height: 17),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                foregroundColor: Colors.red,
                              ),
                              onPressed: () {
                                changeClaimStatus(claim, 'Rejected');
                              },
                              icon: const Icon(Icons.close),
                              label: const Text('Reject'),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: FilledButton.icon(
                              style: FilledButton.styleFrom(
                                backgroundColor: Colors.green,
                              ),
                              onPressed: () {
                                changeClaimStatus(claim, 'Approved');
                              },
                              icon: const Icon(Icons.check),
                              label: const Text('Approve'),
                            ),
                          ),
                        ],
                      ),
                    ],
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton.icon(
                        onPressed: () => deleteClaim(claim),
                        icon: const Icon(Icons.delete_outline, size: 17),
                        label: const Text('Delete Claim'),
                        style: TextButton.styleFrom(
                          foregroundColor: Colors.red,
                        ),
                      ),
                    ),
                  ],
                ),
              );
            }),
        ],
      ),
    );
  }

  // PROFILE PAGE
  Widget profilePage() {
    final lost = items.where((item) => item.type == 'Lost').length;
    final found = items.where((item) => item.type == 'Found').length;

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        const Text(
          'My Profile',
          style: TextStyle(
            fontSize: 26,
            fontWeight: FontWeight.bold,
            color: dark,
          ),
        ),
        const SizedBox(height: 22),
        Container(
          padding: const EdgeInsets.all(25),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [dark, teal, purple],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(23),
          ),
          child: Column(
            children: [
              Container(
                padding: const EdgeInsets.all(5),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.2),
                  shape: BoxShape.circle,
                ),
                child: const CircleAvatar(
                  radius: 42,
                  backgroundColor: Colors.white,
                  child: Icon(Icons.person_rounded, size: 48, color: teal),
                ),
              ),
              const SizedBox(height: 15),
              const Text(
                'Campus Member',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 5),
              const Text(
                'Campus Connect Community',
                style: TextStyle(color: Colors.white70),
              ),
              const SizedBox(height: 15),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Text(
                  'COMMUNITY MEMBER',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 10,
                    letterSpacing: 1,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 25),
        const Text(
          'Your Activity',
          style: TextStyle(
            fontSize: 19,
            fontWeight: FontWeight.bold,
            color: dark,
          ),
        ),
        const SizedBox(height: 13),
        profileStat(Icons.inventory_2_outlined, 'Total Reports', items.length),
        profileStat(Icons.search_rounded, 'Lost Reports', lost),
        profileStat(Icons.check_circle_outline, 'Found Reports', found),
        profileStat(Icons.bookmark_outline, 'Saved Reports', savedItems.length),
        profileStat(
          Icons.assignment_outlined,
          'Submitted Claims',
          claims.length,
        ),
        const SizedBox(height: 15),
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: mint,
            borderRadius: BorderRadius.circular(18),
          ),
          child: const Row(
            children: [
              Icon(Icons.favorite_rounded, color: teal, size: 28),
              SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Together, we make campus life better. Keep helping others!',
                  style: TextStyle(color: dark, fontWeight: FontWeight.w500),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // PROFILE STATISTICS
  Widget profileStat(IconData icon, String title, int value) {
    return Container(
      margin: const EdgeInsets.only(bottom: 11),
      padding: const EdgeInsets.all(17),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Icon(icon, color: teal, size: 24),
          const SizedBox(width: 13),
          Expanded(
            child: Text(
              title,
              style: const TextStyle(color: dark, fontWeight: FontWeight.w500),
            ),
          ),
          Text(
            '$value',
            style: const TextStyle(
              color: teal,
              fontSize: 19,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  // MAIN APP LAYOUT
  @override
  Widget build(BuildContext context) {
    final pages = [
      homePage(),
      explorePage(),
      savedPage(),
      claimsPage(),
      profilePage(),
    ];

    const titles = [
      'Campus Connect',
      'Explore',
      'Saved Items',
      'Item Claims',
      'My Profile',
    ];

    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        elevation: 0,
        title: Text(
          titles[currentIndex],
          style: const TextStyle(color: dark, fontWeight: FontWeight.bold),
        ),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            onPressed: () async {
              await loadItems();
              await loadClaims();
            },
            icon: const Icon(Icons.refresh_rounded, color: dark),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: isLoading
          ? const Center(child: CircularProgressIndicator(color: teal))
          : IndexedStack(index: currentIndex, children: pages),
      floatingActionButton: currentIndex == 0 || currentIndex == 1
          ? FloatingActionButton.extended(
              backgroundColor: teal,
              foregroundColor: Colors.white,
              elevation: 4,
              onPressed: () => openReportForm(),
              icon: const Icon(Icons.add_rounded),
              label: const Text('Report Item'),
            )
          : null,
      bottomNavigationBar: NavigationBar(
        selectedIndex: currentIndex,
        backgroundColor: Colors.white,
        indicatorColor: mint,
        elevation: 8,
        onDestinationSelected: (index) {
          setState(() => currentIndex = index);
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home_rounded, color: teal),
            label: 'Home',
          ),
          NavigationDestination(
            icon: Icon(Icons.explore_outlined),
            selectedIcon: Icon(Icons.explore_rounded, color: teal),
            label: 'Explore',
          ),
          NavigationDestination(
            icon: Icon(Icons.bookmark_border_rounded),
            selectedIcon: Icon(Icons.bookmark_rounded, color: teal),
            label: 'Saved',
          ),
          NavigationDestination(
            icon: Icon(Icons.assignment_outlined),
            selectedIcon: Icon(Icons.assignment_turned_in_rounded, color: teal),
            label: 'Claims',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline_rounded),
            selectedIcon: Icon(Icons.person_rounded, color: teal),
            label: 'Profile',
          ),
        ],
      ),
    );
  }
}
