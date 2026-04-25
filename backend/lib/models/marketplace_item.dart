class MarketplaceItem {
  final String? id;
  final String title;
  final String? category;
  final String? brand;
  final String? patternName;
  final double soldPrice;
  final String currency;
  final DateTime? soldDate;
  final String imageUrl;
  final List<double>? visualEmbedding;
  final String sourcePlatform;
  final String? sourceUrl;

  MarketplaceItem({
    this.id,
    required this.title,
    this.category,
    this.brand,
    this.patternName,
    required this.soldPrice,
    this.currency = 'GBP',
    this.soldDate,
    required this.imageUrl,
    this.visualEmbedding,
    this.sourcePlatform = 'ebay_uk',
    this.sourceUrl,
  });

  Map<String, dynamic> toJson() {
    return {
      if (id != null) 'id': id,
      'title': title,
      'category': category,
      'brand': brand,
      'pattern_name': patternName,
      'sold_price': soldPrice,
      'currency': currency,
      'sold_date': soldDate?.toIso8601String(),
      'image_url': imageUrl,
      if (visualEmbedding != null) 'visual_embedding': visualEmbedding,
      'source_platform': sourcePlatform,
      'source_url': sourceUrl,
    };
  }

  factory MarketplaceItem.fromJson(Map<String, dynamic> json) {
    return MarketplaceItem(
      id: json['id'],
      title: json['title'],
      category: json['category'],
      brand: json['brand'],
      patternName: json['pattern_name'],
      soldPrice: (json['sold_price'] as num).toDouble(),
      currency: json['currency'] ?? 'GBP',
      soldDate: json['sold_date'] != null ? DateTime.parse(json['sold_date']) : null,
      imageUrl: json['image_url'],
      visualEmbedding: (json['visual_embedding'] as List?)?.map((e) => (e as num).toDouble()).toList(),
      sourcePlatform: json['source_platform'] ?? 'ebay_uk',
      sourceUrl: json['source_url'],
    );
  }
}
