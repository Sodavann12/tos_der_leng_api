import 'package:dotenv/dotenv.dart';
import 'package:mongo_dart/mongo_dart.dart';

Map<String, dynamic> p(
  int id,
  String name,
  String region,
  double lat,
  double lon,
  String description,
  List<String> highlights, {
  bool trending = false,
}) {
  final slug = name.toLowerCase().replaceAll(' ', '-');
  return {
    'provinceId': id,
    'name': name,
    'region': region,
    'description': description,
    'heroImage': 'https://example.com/images/$slug.jpg',
    'highlights': highlights,
    'lat': lat,
    'lon': lon,
    'trending': trending,
  };
}

Future<void> main() async {
  final env = DotEnv()..load();
  final db = await Db.create(env['DATABASE_URL']!);
  await db.open();

  final provinces = db.collection('provinces');
  await provinces.deleteMany(<String, dynamic>{});

  await provinces.insertMany([
    p(1, 'Phnom Penh', 'Central', 11.5564, 104.9282,
        'The capital city, blending French colonial architecture with vibrant markets and riverside life.',
        ['Royal Palace', 'National Museum', 'Central Market']),
    p(2, 'Siem Reap', 'North', 13.3633, 103.8564,
        "Gateway to the Angkor temple complex, one of the world's most significant archaeological sites.",
        ['Angkor Wat', 'Ta Prohm', 'Pub Street'],
        trending: true),
    p(3, 'Sihanoukville', 'Coastal', 10.6104, 103.5297,
        'Coastal province known for its beaches and nearby islands.',
        ['Otres Beach', 'Koh Rong', 'Serendipity Beach'],
        trending: true),
    p(4, 'Banteay Meanchey', 'North', 13.5850, 102.9730,
        'Northwest border province with the remote Banteay Chhmar temple and the busy Poipet crossing.',
        ['Banteay Chhmar Temple', 'Poipet', 'Sisophon Market']),
    p(5, 'Battambang', 'West', 13.0957, 103.2022,
        "Cambodia's rice bowl, known for French-era architecture, hilltop temples and the bamboo train.",
        ['Bamboo Train', 'Phnom Sampeau', 'Wat Banan'],
        trending: true),
    p(6, 'Kampong Cham', 'Central', 11.9934, 105.4635,
        'Mekong riverside province with Wat Nokor and a lively river promenade.',
        ['Wat Nokor', 'Mekong riverfront', 'Koh Paen']),
    p(7, 'Kampong Chhnang', 'Central', 12.2500, 104.6667,
        'Tonle Sap province known for floating villages and traditional pottery.',
        ['Floating villages', 'Traditional pottery', 'Tonle Sap lake']),
    p(8, 'Kampong Speu', 'Central', 11.4533, 104.5200,
        'Hill country near the capital, home to Kirirom National Park and palm sugar farms.',
        ['Kirirom National Park', 'Phnom Aural', 'Palm sugar farms']),
    p(9, 'Kampong Thom', 'Central', 12.7112, 104.8887,
        'Home to Sambor Prei Kuk, a UNESCO-listed pre-Angkorian temple site.',
        ['Sambor Prei Kuk', 'Phnom Santuk', 'Stung Sen river']),
    p(10, 'Kampot', 'Coastal', 10.6104, 104.1815,
        'Riverside town known for pepper plantations, colonial shophouses and nearby Bokor National Park.',
        ['Bokor National Park', 'Pepper plantations', 'Kampot riverfront'],
        trending: true),
    p(11, 'Kandal', 'Central', 11.4833, 104.9500,
        'Surrounds the capital, with Koh Dach silk island and the old royal capital of Oudong.',
        ['Koh Dach silk island', 'Oudong', 'Silk weaving']),
    p(12, 'Kep', 'Coastal', 10.4829, 104.3167,
        'Small seaside province famous for its crab market and nearby Rabbit Island.',
        ['Kep Crab Market', 'Kep National Park', 'Rabbit Island']),
    p(13, 'Koh Kong', 'Coastal', 11.6153, 102.9840,
        'Remote coastal province bordering Thailand, with mangroves, waterfalls and the Cardamom Mountains.',
        ['Cardamom Mountains', 'Tatai Waterfall', 'Mangrove forests']),
    p(14, 'Kratie', 'Northeast', 12.4881, 106.0188,
        'Mekong town known for Irrawaddy dolphins and Koh Trong island.',
        ['Irrawaddy dolphins at Kampi', 'Koh Trong island', 'Mekong sunsets']),
    p(15, 'Mondulkiri', 'Northeast', 12.4559, 107.1881,
        'Highland province with pine hills, waterfalls and elephant sanctuaries.',
        ['Bou Sra Waterfall', 'Elephant sanctuary', 'Sen Monorom pine hills'],
        trending: true),
    p(16, 'Oddar Meanchey', 'North', 14.1819, 103.5175,
        "Northern border province, known for the Dangrek Mountains and Anlong Veng's Khmer Rouge history.",
        ['Anlong Veng historical sites', 'Dangrek Mountains', 'Choam border crossing']),
    p(17, 'Pailin', 'West', 12.8489, 102.6093,
        'Western gem-mining town near the Thai border with hills and waterfalls.',
        ['Wat Phnom Yat', 'Pailin gem market', 'Waterfalls and forest']),
    p(18, 'Preah Vihear', 'North', 13.8000, 104.9800,
        'Home to the cliff-top Preah Vihear Temple and the Koh Ker temple site.',
        ['Preah Vihear Temple', 'Koh Ker', 'Tbaeng Meanchey']),
    p(19, 'Prey Veng', 'Central', 11.4840, 105.3250,
        'Rice-growing Mekong province with the hilltop Ba Phnom.',
        ['Ba Phnom', 'Mekong river towns', 'Rice fields']),
    p(20, 'Pursat', 'West', 12.5388, 103.9192,
        'Tonle Sap province with floating villages, marble carving and the Cardamom Mountains.',
        ['Kampong Luong floating village', 'Marble carving', 'Cardamom Mountains']),
    p(21, 'Ratanakiri', 'Northeast', 13.7394, 106.9873,
        'Northeast highlands with the crater lake Yeak Laom, waterfalls and Virachey National Park.',
        ['Yeak Laom Lake', 'Virachey National Park', 'Ka Chanh Waterfall']),
    p(22, 'Stung Treng', 'Northeast', 13.5259, 105.9683,
        'Quiet Mekong province with river islands and community-run ecotourism.',
        ['Mekong Discovery Trail', 'Preah Rumkel', 'Sesan River']),
    p(23, 'Svay Rieng', 'Central', 11.0879, 105.7993,
        'Southeast border province of rice farming and the Bavet crossing to Vietnam.',
        ['Bavet border market', 'Rice-farming villages', 'Svay Rieng town']),
    p(24, 'Takeo', 'Central', 10.9908, 104.7850,
        'Southern province with ancient sites at Angkor Borei and Phnom Da, and the lake at Tonle Bati.',
        ['Angkor Borei', 'Phnom Da', 'Tonle Bati', 'Phnom Chisor']),
    p(25, 'Tboung Khmum', 'Central', 11.8981, 105.6567,
        'Eastern Mekong province of rubber plantations and rural river life.',
        ['Chup rubber plantation', 'Mekong riverside', 'Rural villages']),
  ]);

  print('Seeded 25 provinces');
  await db.close();
}