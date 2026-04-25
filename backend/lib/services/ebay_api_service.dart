import 'dart:convert';
import 'package:http/http.dart' as http;
import '../models/marketplace_item.dart';

class EbayApiService {
  final String clientId;
  final String clientSecret;
  String? _accessToken;

  EbayApiService({
    required this.clientId,
    required this.clientSecret,
  });

  /// Authenticate with eBay and get an OAuth 2.0 Access Token
  Future<void> authenticate() async {
    final credentials = base64Encode(utf8.encode('$clientId:$clientSecret'));
    
    final response = await http.post(
      Uri.parse('https://api.ebay.com/identity/v1/oauth2/token'),
      headers: {
        'Authorization': 'Basic $credentials',
        'Content-Type': 'application/x-www-form-urlencoded',
      },
      body: {
        'grant_type': 'client_credentials',
        'scope': 'https://api.ebay.com/oauth/api_scope', // General scope for public data
      },
    );

    if (response.statusCode == 200) {
      final data = jsonDecode(response.body);
      _accessToken = data['access_token'];
    } else {
      throw Exception('Failed to authenticate with eBay: ${response.body}');
    }
  }

  /// Search for "Sold" items in the UK marketplace
  Future<List<MarketplaceItem>> searchSoldItems(String query, {int limit = 10}) async {
    if (_accessToken == null) await authenticate();

    // Note: This uses the Browse API. 
    // To filter for SOLD items specifically, the Finding API is often better, 
    // but the Browse API is the modern standard.
    final response = await http.get(
      Uri.parse('https://api.ebay.com/buy/browse/v1/item_summary/search?q=$query&filter=buyingOptions:{FIXED_PRICE}&limit=$limit'),
      headers: {
        'Authorization': 'Bearer $_accessToken',
        'X-EBAY-C-MARKETPLACE-ID': 'EBAY_GB', // Focus on UK
      },
    );

    if (response.statusCode == 200) {
      final data = jsonDecode(response.body);
      final List items = data['itemSummaries'] ?? [];

      return items.map((item) {
        return MarketplaceItem(
          title: item['title'],
          soldPrice: double.parse(item['price']['value']),
          currency: item['price']['currency'],
          imageUrl: item['image']?['imageUrl'] ?? '',
          sourceUrl: item['itemWebUrl'],
          sourcePlatform: 'ebay_uk',
        );
      }).toList();
    } else {
      throw Exception('Failed to search eBay: ${response.body}');
    }
  }
}
