// Updated manage_destinations.dart for Admin Dashboard
// Now with live API search for any location worldwide!

import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'api_service.dart';

class ManageDestinations extends StatefulWidget {
  const ManageDestinations({super.key});

  @override
  State<ManageDestinations> createState() => _ManageDestinationsState();
}

class _ManageDestinationsState extends State<ManageDestinations> {
  final _firestore = FirebaseFirestore.instance;
  List<Map<String, dynamic>> destinations = [];
  List<Map<String, dynamic>> featuredDestinations = [];
  bool isLoading = true;
  String searchQuery = "";

  // New: For live location search
  List<Map<String, dynamic>> searchResults = [];
  bool isSearching = false;
  final TextEditingController searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadDestinations();
  }

  Future<void> _loadDestinations() async {
    setState(() => isLoading = true);
    try {
      // Get hardcoded destinations from API
      destinations = ApiService.getPopularDestinations();

      // Get custom featured destinations from Firestore
      QuerySnapshot snapshot = await _firestore
          .collection('featured_destinations')
          .get();

      featuredDestinations = snapshot.docs.map((doc) {
        Map<String, dynamic> data = doc.data() as Map<String, dynamic>;
        data['firestoreId'] = doc.id;
        data['isFeatured'] = true;
        return data;
      }).toList();

      setState(() => isLoading = false);
    } catch (e) {
      print("Error loading destinations: $e");
      setState(() => isLoading = false);
    }
  }

  // NEW: Live search using GeoNames API
  Future<void> _searchLocations(String query) async {
    if (query.length < 2) {
      setState(() {
        searchResults = [];
        isSearching = false;
      });
      return;
    }

    setState(() => isSearching = true);

    try {
      // Use ApiService to search locations
      List<Map<String, dynamic>> locations = await ApiService.searchLocations(
        query,
      );

      setState(() {
        searchResults = locations;
        isSearching = false;
      });
    } catch (e) {
      print("Error searching: $e");
      setState(() {
        searchResults = [];
        isSearching = false;
      });
    }
  }

  // NEW: Add destination from search results
  void _showAddFromSearchDialog() {
    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text("Search & Add Destination"),
          content: SizedBox(
            width: double.maxFinite,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: searchController,
                  decoration: InputDecoration(
                    labelText: "Search any city or location",
                    hintText: "e.g., Paris, Tokyo, Bali...",
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                    prefixIcon: Icon(Icons.search),
                  ),
                  onChanged: (value) {
                    setDialogState(() {
                      searchQuery = value;
                    });
                    // Debounce search
                    Future.delayed(Duration(milliseconds: 500), () {
                      if (value == searchQuery) {
                        _searchLocations(value);
                      }
                    });
                  },
                ),
                SizedBox(height: 15),
                if (isSearching)
                  Center(
                    child: Padding(
                      padding: EdgeInsets.all(20),
                      child: CircularProgressIndicator(),
                    ),
                  ),
                if (!isSearching && searchResults.isNotEmpty)
                  SizedBox(
                    height: 300,
                    child: ListView.builder(
                      shrinkWrap: true,
                      itemCount: searchResults.length,
                      itemBuilder: (context, index) {
                        final location = searchResults[index];
                        return ListTile(
                          leading: Icon(Icons.location_on, color: Colors.blue),
                          title: Text(location['name']),
                          subtitle: Text(
                            "${location['admin'] ?? ''}, ${location['country']}",
                          ),
                          trailing: IconButton(
                            icon: Icon(Icons.add_circle, color: Colors.green),
                            onPressed: () {
                              _addLocationAsDestination(location);
                              Navigator.pop(context);
                            },
                          ),
                        );
                      },
                    ),
                  ),
                if (!isSearching &&
                    searchResults.isEmpty &&
                    searchQuery.length >= 2)
                  Padding(
                    padding: EdgeInsets.all(20),
                    child: Text(
                      "No locations found. Try different search.",
                      style: TextStyle(color: Colors.grey),
                      textAlign: TextAlign.center,
                    ),
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () {
                searchController.clear();
                Navigator.pop(context);
              },
              child: Text("Cancel"),
            ),
          ],
        ),
      ),
    );
  }

  // NEW: Convert search location to destination
  Future<void> _addLocationAsDestination(Map<String, dynamic> location) async {
    try {
      // Calculate dynamic price based on location
      String price = ApiService.calculatePrice(location);

      await _firestore.collection('featured_destinations').add({
        'name': location['name'],
        'country': location['country'],
        'price': price,
        'category': ApiService.determineCategory(location),
        'rating': ApiService.calculateRating(location),
        'image': ApiService.getImageForLocation(location['name']),
        'description': 'Discover ${location['name']}, ${location['country']}',
        'latitude': double.parse(location['lat'].toString()),
        'longitude': double.parse(location['lng'].toString()),
        'population': location['population'],
        'createdAt': FieldValue.serverTimestamp(),
        'isCustom': true,
      });

      Fluttertoast.showToast(msg: "✅ ${location['name']} added!");
      _loadDestinations();
    } catch (e) {
      Fluttertoast.showToast(msg: "Error: ${e.toString()}");
    }
  }

  void _showAddDestinationDialog() {
    final TextEditingController nameController = TextEditingController();
    final TextEditingController countryController = TextEditingController();
    final TextEditingController priceController = TextEditingController();
    final TextEditingController descriptionController = TextEditingController();
    final TextEditingController imageController = TextEditingController();
    final TextEditingController latController = TextEditingController();
    final TextEditingController lngController = TextEditingController();
    String selectedCategory = 'Cities';
    double rating = 4.5;

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text("Add Custom Destination"),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameController,
                  decoration: InputDecoration(
                    labelText: "Destination Name *",
                    border: OutlineInputBorder(),
                  ),
                ),
                SizedBox(height: 10),
                TextField(
                  controller: countryController,
                  decoration: InputDecoration(
                    labelText: "Country *",
                    border: OutlineInputBorder(),
                  ),
                ),
                SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: latController,
                        keyboardType: TextInputType.number,
                        decoration: InputDecoration(
                          labelText: "Latitude",
                          border: OutlineInputBorder(),
                        ),
                      ),
                    ),
                    SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: lngController,
                        keyboardType: TextInputType.number,
                        decoration: InputDecoration(
                          labelText: "Longitude",
                          border: OutlineInputBorder(),
                        ),
                      ),
                    ),
                  ],
                ),
                SizedBox(height: 10),
                TextField(
                  controller: priceController,
                  decoration: InputDecoration(
                    labelText: "Price (e.g., \$850) *",
                    border: OutlineInputBorder(),
                  ),
                ),
                SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: selectedCategory,
                  decoration: InputDecoration(
                    labelText: "Category",
                    border: OutlineInputBorder(),
                  ),
                  items: ['Beach', 'Mountains', 'Cities', 'Nature']
                      .map(
                        (cat) => DropdownMenuItem(value: cat, child: Text(cat)),
                      )
                      .toList(),
                  onChanged: (value) {
                    setDialogState(() {
                      selectedCategory = value!;
                    });
                  },
                ),
                SizedBox(height: 10),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text("Rating: ${rating.toStringAsFixed(1)}"),
                    Slider(
                      value: rating,
                      min: 1,
                      max: 5,
                      divisions: 8,
                      label: rating.toStringAsFixed(1),
                      onChanged: (value) {
                        setDialogState(() {
                          rating = value;
                        });
                      },
                    ),
                  ],
                ),
                TextField(
                  controller: imageController,
                  decoration: InputDecoration(
                    labelText: "Image URL",
                    border: OutlineInputBorder(),
                    hintText: "https://...",
                  ),
                ),
                SizedBox(height: 10),
                TextField(
                  controller: descriptionController,
                  maxLines: 3,
                  decoration: InputDecoration(
                    labelText: "Description",
                    border: OutlineInputBorder(),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text("Cancel"),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Color(0xFF1A237E),
              ),
              onPressed: () async {
                if (nameController.text.isEmpty ||
                    countryController.text.isEmpty ||
                    priceController.text.isEmpty) {
                  Fluttertoast.showToast(msg: "Please fill required fields");
                  return;
                }

                await _addDestination(
                  nameController.text,
                  countryController.text,
                  priceController.text,
                  selectedCategory,
                  rating,
                  imageController.text.isEmpty
                      ? 'https://source.unsplash.com/800x600/?${nameController.text.replaceAll(' ', '-')},travel'
                      : imageController.text,
                  descriptionController.text,
                  latController.text,
                  lngController.text,
                );
                Navigator.pop(context);
              },
              child: Text("Add"),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _addDestination(
    String name,
    String country,
    String price,
    String category,
    double rating,
    String image,
    String description,
    String lat,
    String lng,
  ) async {
    try {
      Map<String, dynamic> data = {
        'name': name,
        'country': country,
        'price': price,
        'category': category,
        'rating': rating,
        'image': image,
        'description': description.isEmpty
            ? 'Discover $name, $country'
            : description,
        'createdAt': FieldValue.serverTimestamp(),
      };

      // Add coordinates if provided
      if (lat.isNotEmpty && lng.isNotEmpty) {
        data['latitude'] = double.parse(lat);
        data['longitude'] = double.parse(lng);
      }

      await _firestore.collection('featured_destinations').add(data);

      Fluttertoast.showToast(msg: "✅ Destination added!");
      _loadDestinations();
    } catch (e) {
      Fluttertoast.showToast(msg: "Error: ${e.toString()}");
    }
  }

  Future<void> _deleteFeaturedDestination(String firestoreId) async {
    try {
      await _firestore
          .collection('featured_destinations')
          .doc(firestoreId)
          .delete();
      Fluttertoast.showToast(msg: "Destination deleted");
      _loadDestinations();
    } catch (e) {
      Fluttertoast.showToast(msg: "Error: ${e.toString()}");
    }
  }

  List<Map<String, dynamic>> get filteredDestinations {
    List<Map<String, dynamic>> all = [...destinations, ...featuredDestinations];
    if (searchQuery.isEmpty) return all;
    return all.where((dest) {
      String name = (dest['name'] ?? '').toString().toLowerCase();
      String country = (dest['country'] ?? '').toString().toLowerCase();
      return name.contains(searchQuery.toLowerCase()) ||
          country.contains(searchQuery.toLowerCase());
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text("Manage Destinations"),
        backgroundColor: Color(0xFF1A237E),
        actions: [
          IconButton(icon: Icon(Icons.refresh), onPressed: _loadDestinations),
        ],
      ),
      body: Column(
        children: [
          // Search Bar
          Container(
            padding: EdgeInsets.all(15),
            color: Colors.white,
            child: TextField(
              onChanged: (value) {
                setState(() {
                  searchQuery = value;
                });
              },
              decoration: InputDecoration(
                hintText: "Search destinations...",
                prefixIcon: Icon(Icons.search),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
          ),

          // Statistics
          Container(
            padding: EdgeInsets.symmetric(horizontal: 15, vertical: 10),
            color: Colors.blue.shade50,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _buildStatChip(
                  "Total",
                  filteredDestinations.length,
                  Colors.blue,
                ),
                _buildStatChip("Hardcoded", destinations.length, Colors.orange),
                _buildStatChip(
                  "Featured",
                  featuredDestinations.length,
                  Colors.green,
                ),
              ],
            ),
          ),

          // Destinations List
          Expanded(
            child: isLoading
                ? Center(child: CircularProgressIndicator())
                : filteredDestinations.isEmpty
                ? Center(
                    child: Text(
                      "No destinations found",
                      style: TextStyle(fontSize: 16, color: Colors.grey),
                    ),
                  )
                : ListView.builder(
                    padding: EdgeInsets.all(15),
                    itemCount: filteredDestinations.length,
                    itemBuilder: (context, index) {
                      return _buildDestinationCard(filteredDestinations[index]);
                    },
                  ),
          ),
        ],
      ),
      floatingActionButton: Column(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          // NEW: Search & Add button
          FloatingActionButton.extended(
            onPressed: _showAddFromSearchDialog,
            backgroundColor: Colors.green,
            heroTag: 'search_add',
            icon: Icon(Icons.travel_explore),
            label: Text("Search & Add"),
          ),
          SizedBox(height: 10),
          // Manual Add button
          FloatingActionButton.extended(
            onPressed: _showAddDestinationDialog,
            backgroundColor: Color(0xFF1A237E),
            heroTag: 'manual_add',
            icon: Icon(Icons.add),
            label: Text("Manual Add"),
          ),
        ],
      ),
    );
  }

  Widget _buildStatChip(String label, int count, Color color) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color),
      ),
      child: Text(
        "$label: $count",
        style: TextStyle(
          color: color,
          fontWeight: FontWeight.bold,
          fontSize: 12,
        ),
      ),
    );
  }

  Widget _buildDestinationCard(Map<String, dynamic> dest) {
    bool isFeatured = dest['isFeatured'] ?? false;
    bool hasCoordinates = dest['latitude'] != null && dest['longitude'] != null;

    return Container(
      margin: EdgeInsets.only(bottom: 15),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(15),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 10,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        children: [
          // Image
          ClipRRect(
            borderRadius: BorderRadius.vertical(top: Radius.circular(15)),
            child: Image.network(
              dest['image'] ?? '',
              height: 150,
              width: double.infinity,
              fit: BoxFit.cover,
              errorBuilder: (context, error, stack) => Container(
                height: 150,
                color: Colors.grey.shade300,
                child: Icon(Icons.image, size: 50, color: Colors.grey),
              ),
            ),
          ),

          // Details
          Padding(
            padding: EdgeInsets.all(15),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        dest['name'] ?? 'Unknown',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    if (isFeatured)
                      Container(
                        padding: EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.green,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          "FEATURED",
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    if (hasCoordinates) SizedBox(width: 5),
                    if (hasCoordinates)
                      Container(
                        padding: EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.blue,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.location_on,
                              size: 12,
                              color: Colors.white,
                            ),
                            SizedBox(width: 3),
                            Text(
                              "GPS",
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
                SizedBox(height: 5),
                Row(
                  children: [
                    Icon(Icons.location_on, size: 16, color: Colors.grey),
                    SizedBox(width: 5),
                    Text(
                      dest['country'] ?? '',
                      style: TextStyle(color: Colors.grey),
                    ),
                    SizedBox(width: 15),
                    Icon(Icons.category, size: 16, color: Colors.grey),
                    SizedBox(width: 5),
                    Text(
                      dest['category'] ?? '',
                      style: TextStyle(color: Colors.grey),
                    ),
                  ],
                ),
                if (hasCoordinates) ...[
                  SizedBox(height: 5),
                  Text(
                    "📍 ${dest['latitude']}, ${dest['longitude']}",
                    style: TextStyle(
                      fontSize: 11,
                      color: Colors.blue.shade700,
                      fontStyle: FontStyle.italic,
                    ),
                  ),
                ],
                SizedBox(height: 10),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.star, color: Colors.amber, size: 18),
                        SizedBox(width: 5),
                        Text(
                          (dest['rating'] ?? 0).toString(),
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),
                    Text(
                      dest['price'] ?? '\$0',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF1A237E),
                      ),
                    ),
                  ],
                ),
                if (isFeatured) ...[
                  SizedBox(height: 10),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      TextButton.icon(
                        onPressed: () {
                          showDialog(
                            context: context,
                            builder: (context) => AlertDialog(
                              title: Text("Delete Destination"),
                              content: Text(
                                "Are you sure you want to delete this featured destination?",
                              ),
                              actions: [
                                TextButton(
                                  onPressed: () => Navigator.pop(context),
                                  child: Text("Cancel"),
                                ),
                                ElevatedButton(
                                  onPressed: () {
                                    _deleteFeaturedDestination(
                                      dest['firestoreId'],
                                    );
                                    Navigator.pop(context);
                                  },
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: Colors.red,
                                  ),
                                  child: Text("Delete"),
                                ),
                              ],
                            ),
                          );
                        },
                        icon: Icon(Icons.delete, size: 18),
                        label: Text("Delete"),
                        style: TextButton.styleFrom(
                          foregroundColor: Colors.red,
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    searchController.dispose();
    super.dispose();
  }
}
