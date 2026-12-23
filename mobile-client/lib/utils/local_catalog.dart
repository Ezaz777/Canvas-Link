/// Bundled starter-pack wallpapers.
/// Lets users (and Play reviewers) use the app without a Pinterest account
/// and without any network connection.
class LocalCatalog {
  LocalCatalog._();

  static const String starterBoardId = 'local_starter';
  static const String starterBoardName = 'Starter Pack';

  static const List<Map<String, String>> _walls = [
    {
      'id': 'local_tokyo_neon',
      'title': 'Tokyo Neon Nights',
      'asset': 'assets/wallpapers/tokyo_neon.jpg',
    },
    {
      'id': 'local_alpine_dawn',
      'title': 'Alpine Dawn',
      'asset': 'assets/wallpapers/alpine_dawn.jpg',
    },
    {
      'id': 'local_cosmos_nebula',
      'title': 'Cosmos Nebula',
      'asset': 'assets/wallpapers/cosmos_nebula.jpg',
    },
    {
      'id': 'local_ghibli_anime',
      'title': 'Ghibli Skies',
      'asset': 'assets/wallpapers/ghibli_anime.jpg',
    },
    {
      'id': 'local_neo_seoul',
      'title': 'Neo Seoul',
      'asset': 'assets/wallpapers/neo_seoul.jpg',
    },
    {
      'id': 'local_brutalist_arch',
      'title': 'Brutalist Arch',
      'asset': 'assets/wallpapers/brutalist_arch.jpg',
    },
    {
      'id': 'local_nordic_cozy',
      'title': 'Nordic Cozy',
      'asset': 'assets/wallpapers/nordic_cozy.jpg',
    },
    {
      'id': 'local_sahara_4k',
      'title': 'Sahara 4K',
      'asset': 'assets/wallpapers/sahara_4k.jpg',
    },
  ];

  /// Pins shaped like the API response so every screen can render them.
  static List<Map<String, dynamic>> pins() => _walls
      .map((w) => <String, dynamic>{
            'id': w['id'],
            'title': w['title'],
            'image_url': w['asset'],
            'fallback_url': null,
            'is_flagged': false,
          })
      .toList();

  static List<String> previewAssets() =>
      _walls.take(3).map((w) => w['asset']!).toList();

  static Map<String, dynamic> starterBoard() => {
        'id': starterBoardId,
        'name': 'Starter Pack (Bundled Wallpapers)',
        'description':
            '8 wallpapers included in the app. Works without any account or internet connection.',
        'category': 'Starter',
        'cover_image_url': _walls.first['asset'],
        'preview_urls': previewAssets(),
        'pin_count': _walls.length,
      };

  static bool isLocalImage(String? url) =>
      url != null && url.startsWith('assets/');
}
