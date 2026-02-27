import 'dart:convert';
import 'package:http/http.dart' as http;

class ApiService {
  static const String geonamesUsername = 'hassnain11';

  // Search locations using GeoNames API
  static Future<List<Map<String, dynamic>>> searchLocations(
    String query,
  ) async {
    if (query.isEmpty || query.length < 2) return [];

    try {
      final response = await http.get(
        Uri.parse(
          'https://secure.geonames.org/searchJSON?q=$query&maxRows=20&username=$geonamesUsername&featureClass=P&style=FULL',
        ),
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        List results = data['geonames'] ?? [];

        List<Map<String, dynamic>> locations = [];
        for (var item in results) {
          locations.add({
            'id': item['geonameId'].toString(),
            'name': item['name'],
            'country': item['countryName'] ?? '',
            'admin': item['adminName1'] ?? '',
            'population': item['population'] ?? 0,
            'lat': item['lat'],
            'lng': item['lng'],
          });
        }
        return locations;
      }
      return [];
    } catch (e) {
      print("Error searching locations: $e");
      return [];
    }
  }

  // PUBLIC: Calculate dynamic price based on location factors
  static String calculatePrice(Map<String, dynamic> location) {
    int population = location['population'] ?? 0;
    String country = location['country'] ?? '';

    // Base price
    int basePrice = 600;

    // Adjust by population
    if (population > 5000000) {
      basePrice += 400;
    } else if (population > 1000000) {
      basePrice += 250;
    } else if (population > 500000) {
      basePrice += 150;
    } else if (population > 100000) {
      basePrice += 50;
    }

    // Adjust by country
    List<String> expensiveCountries = [
      'Switzerland',
      'Norway',
      'Iceland',
      'Denmark',
      'Singapore',
      'Australia',
      'Japan',
      'United States',
      'United Kingdom',
      'France',
      'Sweden',
      'Finland',
      'Netherlands',
      'Belgium',
      'Austria',
      'Germany',
    ];

    List<String> moderateCountries = [
      'Spain',
      'Italy',
      'Portugal',
      'Greece',
      'South Korea',
      'United Arab Emirates',
      'Canada',
      'New Zealand',
      'Ireland',
      'Israel',
    ];

    List<String> affordableCountries = [
      'Thailand',
      'Vietnam',
      'Indonesia',
      'Malaysia',
      'Philippines',
      'India',
      'Pakistan',
      'Egypt',
      'Morocco',
      'Turkey',
      'Mexico',
      'Peru',
      'Colombia',
      'Argentina',
      'Brazil',
      'Poland',
      'Czech Republic',
    ];

    if (expensiveCountries.contains(country)) {
      basePrice += 350;
    } else if (moderateCountries.contains(country)) {
      basePrice += 150;
    } else if (affordableCountries.contains(country)) {
      basePrice -= 100;
    }

    // Add randomness
    int randomFactor = (population % 100) - 50;
    basePrice += randomFactor;

    // Round to nearest 50
    basePrice = ((basePrice / 50).round() * 50);

    // Ensure minimum
    if (basePrice < 400) basePrice = 400;

    return "\$$basePrice";
  }

  // PUBLIC: Calculate rating based on population
  static double calculateRating(Map<String, dynamic> location) {
    int population = location['population'] ?? 0;

    if (population > 5000000) return 4.8;
    if (population > 2000000) return 4.7;
    if (population > 1000000) return 4.6;
    if (population > 500000) return 4.5;
    if (population > 100000) return 4.4;
    return 4.3;
  }

  // PUBLIC: Determine category based on location data
  static String determineCategory(Map<String, dynamic> location) {
    String country = location['country'] ?? '';
    String name = location['name'] ?? '';

    // Beach destinations
    List<String> beachCountries = [
      'Maldives',
      'Thailand',
      'Indonesia',
      'Philippines',
      'Greece',
      'Spain',
      'Italy',
      'Mexico',
      'Brazil',
    ];
    if (beachCountries.contains(country)) return 'Beach';

    // Mountain destinations
    if (name.toLowerCase().contains('mount') ||
        name.toLowerCase().contains('alps') ||
        name.toLowerCase().contains('peak')) {
      return 'Mountains';
    }

    // Nature destinations
    List<String> natureKeywords = [
      'national',
      'park',
      'forest',
      'lake',
      'valley',
    ];
    for (var keyword in natureKeywords) {
      if (name.toLowerCase().contains(keyword)) {
        return 'Nature';
      }
    }

    // Default to Cities
    return 'Cities';
  }

  // PUBLIC: Get image for location
  static String getImageForLocation(String locationName) {
    return 'https://source.unsplash.com/800x600/?${locationName.replaceAll(' ', '-')},travel,city';
  }

  // Search places using REST Countries + City search
  static Future<List<Map<String, dynamic>>> searchPlaces(String query) async {
    if (query.isEmpty || query.length < 2) return getPopularDestinations();

    try {
      List<Map<String, dynamic>> locations = await searchLocations(query);

      if (locations.isNotEmpty) {
        return locations.map((loc) {
          return {
            'id': 'custom_${loc['id']}',
            'name': loc['name'],
            'country': loc['country'],
            'rating': calculateRating(loc),
            'price': calculatePrice(loc),
            'category': determineCategory(loc),
            'image': getImageForLocation(loc['name']),
            'description': 'Discover ${loc['name']}, ${loc['country']}',
            'latitude': double.parse(loc['lat'].toString()),
            'longitude': double.parse(loc['lng'].toString()),
            'isCustom': true,
          };
        }).toList();
      }

      return getPopularDestinations().where((dest) {
        return dest['name'].toLowerCase().contains(query.toLowerCase()) ||
            dest['country'].toLowerCase().contains(query.toLowerCase());
      }).toList();
    } catch (e) {
      print("Error searching places: $e");
      return getPopularDestinations();
    }
  }

  // Validate location exists
  static Future<bool> validateLocation(String location) async {
    try {
      String searchTerm = location.split(',').first.trim();
      List<Map<String, dynamic>> results = await searchLocations(searchTerm);
      return results.isNotEmpty;
    } catch (e) {
      print("Error validating location: $e");
      return false;
    }
  }

  // Get country info from REST Countries API
  static Future<Map<String, dynamic>?> getCountryInfo(
    String countryName,
  ) async {
    try {
      final response = await http.get(
        Uri.parse('https://restcountries.com/v3.1/name/$countryName'),
      );

      if (response.statusCode == 200) {
        List data = json.decode(response.body);
        if (data.isNotEmpty) {
          return data[0];
        }
      }
      return null;
    } catch (e) {
      print("Error getting country info: $e");
      return null;
    }
  }

  // Popular destinations (fallback/featured)
  static List<Map<String, dynamic>> getPopularDestinations() {
    return [
      {
        'id': 'bali_indonesia',
        'name': 'Bali',
        'country': 'Indonesia',
        'rating': 4.8,
        'price': '\$850',
        'category': 'Beach',
        'image':
            'https://images.unsplash.com/photo-1537996194471-e657df975ab4?w=800',
        'description':
            'Tropical paradise with stunning beaches, rice terraces, and vibrant culture.',
        'latitude': -8.3405,
        'longitude': 115.0920,
      },
      {
        'id': 'paris_france',
        'name': 'Paris',
        'country': 'France',
        'rating': 4.9,
        'price': '\$1200',
        'category': 'Cities',
        'image':
            'https://images.unsplash.com/photo-1502602898657-3e91760cbb34?w=800',
        'description':
            'The City of Light, famous for the Eiffel Tower, art, and cuisine.',
        'latitude': 48.8566,
        'longitude': 2.3522,
      },
      {
        'id': 'tokyo_japan',
        'name': 'Tokyo',
        'country': 'Japan',
        'rating': 4.7,
        'price': '\$1100',
        'category': 'Cities',
        'image':
            'https://images.unsplash.com/photo-1540959733332-eab4deabeeaf?w=800',
        'description':
            'Modern metropolis blending tradition with cutting-edge technology.',
        'latitude': 35.6762,
        'longitude': 139.6503,
      },
      {
        'id': 'maldives',
        'name': 'Maldives',
        'country': 'Maldives',
        'rating': 4.9,
        'price': '\$1200',
        'category': 'Beach',
        'image':
            'https://images.unsplash.com/photo-1514282401047-d79a71a590e8?w=800',
        'description':
            'Luxury island paradise with crystal-clear waters and overwater villas.',
        'latitude': 3.2028,
        'longitude': 73.2207,
      },
      {
        'id': 'santorini_greece',
        'name': 'Santorini',
        'country': 'Greece',
        'rating': 4.8,
        'price': '\$950',
        'category': 'Beach',
        'image':
            'https://images.unsplash.com/photo-1613395877344-13d4a8e0d49e?w=800',
        'description':
            'Iconic white buildings and blue domes overlooking the Aegean Sea.',
        'latitude': 36.3932,
        'longitude': 25.4615,
      },
      {
        'id': 'dubai_uae',
        'name': 'Dubai',
        'country': 'UAE',
        'rating': 4.7,
        'price': '\$800',
        'category': 'Cities',
        'image':
            'https://images.unsplash.com/photo-1512453979798-5ea266f8880c?w=800',
        'description':
            'Ultra-modern city with world-record skyscrapers and luxury shopping.',
        'latitude': 25.2048,
        'longitude': 55.2708,
      },
      {
        'id': 'swiss_alps',
        'name': 'Swiss Alps',
        'country': 'Switzerland',
        'rating': 4.9,
        'price': '\$1400',
        'category': 'Mountains',
        'image':
            'https://images.unsplash.com/photo-1531366936337-7c912a4589a7?w=800',
        'description':
            'Majestic mountain ranges perfect for skiing and hiking.',
        'latitude': 46.8182,
        'longitude': 8.2275,
      },
      {
        'id': 'amazon_rainforest',
        'name': 'Amazon Rainforest',
        'country': 'Brazil',
        'rating': 4.6,
        'price': '\$900',
        'category': 'Nature',
        'image':
            'https://images.unsplash.com/photo-1516026672322-bc52d61a55d5?w=800',
        'description':
            'World\'s largest tropical rainforest with incredible biodiversity.',
        'latitude': -3.4653,
        'longitude': -62.2159,
      },
      {
        'id': 'new_york',
        'name': 'New York',
        'country': 'USA',
        'rating': 4.8,
        'price': '\$1000',
        'category': 'Cities',
        'image':
            'https://images.unsplash.com/photo-1496442226666-8d4d0e62e6e9?w=800',
        'description':
            'The city that never sleeps, iconic skyline and diverse culture.',
        'latitude': 40.7128,
        'longitude': -74.0060,
      },
      {
        'id': 'mount_fuji',
        'name': 'Mount Fuji',
        'country': 'Japan',
        'rating': 4.7,
        'price': '\$750',
        'category': 'Mountains',
        'image':
            'https://images.unsplash.com/photo-1490806843957-31f4c9a91c65?w=800',
        'description': 'Japan\'s highest mountain and cultural icon.',
        'latitude': 35.3606,
        'longitude': 138.7274,
      },
      {
        'id': 'bora_bora',
        'name': 'Bora Bora',
        'country': 'French Polynesia',
        'rating': 5.0,
        'price': '\$1800',
        'category': 'Beach',
        'image':
            'https://images.unsplash.com/photo-1589197331516-7f36f4498906?w=800',
        'description': 'Luxury tropical island with turquoise lagoons.',
        'latitude': -16.5004,
        'longitude': -151.7415,
      },
      {
        'id': 'banff',
        'name': 'Banff',
        'country': 'Canada',
        'rating': 4.8,
        'price': '\$850',
        'category': 'Nature',
        'image':
            'https://images.unsplash.com/photo-1503614472-8c93d56e92ce?w=800',
        'description':
            'Stunning Canadian Rockies with pristine lakes and wildlife.',
        'latitude': 51.1784,
        'longitude': -115.5708,
      },
      {
        'id': 'iceland',
        'name': 'Reykjavik',
        'country': 'Iceland',
        'rating': 4.9,
        'price': '\$1300',
        'category': 'Nature',
        'image':
            'https://images.unsplash.com/photo-1504893524553-b855bce32c67?w=800',
        'description':
            'Land of fire and ice, northern lights and geothermal wonders.',
        'latitude': 64.1466,
        'longitude': -21.9426,
      },
      {
        'id': 'rome_italy',
        'name': 'Rome',
        'country': 'Italy',
        'rating': 4.8,
        'price': '\$900',
        'category': 'Cities',
        'image':
            'https://images.unsplash.com/photo-1552832230-c0197dd311b5?w=800',
        'description':
            'Ancient city with incredible history, architecture, and cuisine.',
        'latitude': 41.9028,
        'longitude': 12.4964,
      },
      {
        'id': 'machu_picchu',
        'name': 'Machu Picchu',
        'country': 'Peru',
        'rating': 5.0,
        'price': '\$1100',
        'category': 'Mountains',
        'image':
            'https://images.unsplash.com/photo-1587595431973-160d0d94add1?w=800',
        'description': 'Ancient Incan city high in the Andes Mountains.',
        'latitude': -13.1631,
        'longitude': -72.5450,
      },
      {
        'id': 'london',
        'name': 'London',
        'country': 'United Kingdom',
        'rating': 4.7,
        'price': '\$1100',
        'category': 'Cities',
        'image':
            'https://images.unsplash.com/photo-1513635269975-59663e0ac1ad?w=800',
        'description':
            'Historic city with royal palaces, Big Ben, and world-class museums.',
        'latitude': 51.5074,
        'longitude': -0.1278,
      },
      {
        'id': 'phuket',
        'name': 'Phuket',
        'country': 'Thailand',
        'rating': 4.6,
        'price': '\$700',
        'category': 'Beach',
        'image':
            'https://images.unsplash.com/photo-1589394815804-964ed0be2eb5?w=800',
        'description':
            'Thailand\'s largest island with beautiful beaches and nightlife.',
        'latitude': 7.8804,
        'longitude': 98.3923,
      },
      {
        'id': 'barcelona',
        'name': 'Barcelona',
        'country': 'Spain',
        'rating': 4.8,
        'price': '\$880',
        'category': 'Cities',
        'image':
            'https://images.unsplash.com/photo-1583422409516-2895a77efded?w=800',
        'description':
            'Vibrant city with Gaudi architecture and Mediterranean beaches.',
        'latitude': 41.3851,
        'longitude': 2.1734,
      },
      {
        'id': 'sydney',
        'name': 'Sydney',
        'country': 'Australia',
        'rating': 4.8,
        'price': '\$1150',
        'category': 'Cities',
        'image':
            'https://images.unsplash.com/photo-1506973035872-a4ec16b8e8d9?w=800',
        'description':
            'Iconic harbor city with Opera House and beautiful beaches.',
        'latitude': -33.8688,
        'longitude': 151.2093,
      },
      {
        'id': 'amsterdam',
        'name': 'Amsterdam',
        'country': 'Netherlands',
        'rating': 4.7,
        'price': '\$920',
        'category': 'Cities',
        'image':
            'https://images.unsplash.com/photo-1534351590666-13e3e96b5017?w=800',
        'description': 'Charming city with canals, museums, and bike culture.',
        'latitude': 52.3676,
        'longitude': 4.9041,
      },
    ];
  }

  // Get destination by ID
  static Map<String, dynamic>? getDestinationById(String id) {
    try {
      return getPopularDestinations().firstWhere((dest) => dest['id'] == id);
    } catch (e) {
      return null;
    }
  }
}
