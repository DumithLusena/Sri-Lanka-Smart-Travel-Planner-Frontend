import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'data/models/destination.dart';
import 'providers/destination_provider.dart';
import 'screens/trip/destination_picker_sheet.dart';

class FakeDestinationProvider extends ChangeNotifier
    implements DestinationProvider {
  final List<Destination> _destinations = [
    Destination(
      id: 1,
      name: 'Ella',
      slug: 'ella',
      province: 'Uva',
      district: 'Badulla',
      shortDescription: 'Beautiful mountain destination',
      description: 'Explore the beautiful hills of Ella.',
      highlights: ['Nine Arch Bridge', 'Little Adams Peak'],
      bestTimeToVisit: 'December - March',
      recommendedDurationDays: 2,
      avgDailyCostLkr: 5000,
      latitude: 6.8667,
      longitude: 81.0466,
      rating: 4.8,
      isFeatured: true,
      popularityScore: 95,
      category: const DestinationCategory(
        id: 1,
        name: 'Nature',
        slug: 'nature',
        icon: 'nature',
      ),
    ),
    Destination(
      id: 2,
      name: 'Sigiriya',
      slug: 'sigiriya',
      province: 'Central',
      district: 'Matale',
      shortDescription: 'Ancient rock fortress',
      description: 'Visit the famous Sigiriya rock fortress.',
      highlights: ['Lion Rock', 'Museum'],
      bestTimeToVisit: 'January - April',
      recommendedDurationDays: 1,
      avgDailyCostLkr: 7000,
      latitude: 7.9570,
      longitude: 80.7603,
      rating: 4.9,
      isFeatured: true,
      popularityScore: 90,
      category: const DestinationCategory(
        id: 2,
        name: 'Historical',
        slug: 'historical',
        icon: 'history',
      ),
    ),
    Destination(
      id: 3,
      name: 'Galle Fort',
      slug: 'galle-fort',
      province: 'Southern',
      district: 'Galle',
      shortDescription: 'Historic coastal fort',
      description: 'Explore the historic streets of Galle Fort.',
      highlights: ['Lighthouse', 'Dutch Fort'],
      bestTimeToVisit: 'November - April',
      recommendedDurationDays: 1,
      avgDailyCostLkr: 4000,
      latitude: 6.0260,
      longitude: 80.2168,
      rating: 4.7,
      isFeatured: false,
      popularityScore: 85,
      category: const DestinationCategory(
        id: 3,
        name: 'Historical',
        slug: 'historical',
        icon: 'history',
      ),
    ),
    Destination(
      id: 4,
      name: 'Mirissa',
      slug: 'mirissa',
      province: 'Southern',
      district: 'Matara',
      shortDescription: 'Beautiful beach destination',
      description: 'Enjoy the beach and coastal views.',
      highlights: ['Beach', 'Coconut Tree Hill'],
      bestTimeToVisit: 'November - April',
      recommendedDurationDays: 2,
      avgDailyCostLkr: 6000,
      latitude: 5.9483,
      longitude: 80.4716,
      rating: 4.6,
      isFeatured: true,
      popularityScore: 80,
      category: const DestinationCategory(
        id: 4,
        name: 'Beach',
        slug: 'beach',
        icon: 'beach',
      ),
    ),
  ];

  @override
  List<Destination> get all => _destinations;

  @override
  dynamic noSuchMethod(Invocation invocation) {
    return super.noSuchMethod(invocation);
  }
}

void main() {
  runApp(
    ChangeNotifierProvider<DestinationProvider>(
      create: (_) => FakeDestinationProvider(),
      child: const DestinationTestApp(),
    ),
  );
}

class DestinationTestApp extends StatefulWidget {
  const DestinationTestApp({super.key});

  @override
  State<DestinationTestApp> createState() => _DestinationTestAppState();
}

class _DestinationTestAppState extends State<DestinationTestApp> {
  List<int> selectedIds = [];

  Future<void> openPicker() async {
    final result = await showDestinationPicker(
      context,
      selected: selectedIds,
    );

    if (result != null) {
      setState(() {
        selectedIds = result;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorSchemeSeed: Colors.teal,
        useMaterial3: true,
      ),
      home: Scaffold(
        appBar: AppBar(
          title: const Text('Destination Picker Test'),
        ),
        body: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Selected Destinations',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 15),
              Text('Selected IDs: $selectedIds'),
              const SizedBox(height: 25),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: openPicker,
                  icon: const Icon(Icons.place),
                  label: const Text('Choose Destinations'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
