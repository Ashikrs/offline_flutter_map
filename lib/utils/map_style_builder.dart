import 'dart:convert';

import '../models/state_map.dart';

// Minimal OpenMapTiles-compatible style for a self-built Planetiler archive.
// For polished cartography, bundle a full OpenMapTiles style with its sprites
// and fonts; keep all its resource URLs local when in offline-only mode.
class MapStyleBuilder {
  static String build(StateMap state, String mbtilesPath, String glyphsUrl) {
    final name = [
      'coalesce',
      ['get', 'name_en'],
      ['get', 'name'],
    ];
    Map<String, dynamic> fill(
      String id,
      String sourceLayer,
      String color, {
      int? minzoom,
    }) => {
      'id': id,
      'type': 'fill',
      'source': 'osm',
      'source-layer': sourceLayer,
      'minzoom': ?minzoom,
      'paint': {'fill-color': color},
    };
    Map<String, dynamic> symbol(
      String id,
      String sourceLayer, {
      int? minzoom,
      int size = 12,
      bool line = false,
    }) => {
      'id': id,
      'type': 'symbol',
      'source': 'osm',
      'source-layer': sourceLayer,
      'minzoom': ?minzoom,
      'layout': {
        'text-field': name,
        'text-font': ['Noto Sans Regular'],
        'text-size': size,
        'text-max-width': 9,
        if (line) 'symbol-placement': 'line',
      },
      'paint': {
        'text-color': '#273744',
        'text-halo-color': '#ffffff',
        'text-halo-width': 1.25,
      },
    };

    return jsonEncode({
      'version': 8,
      'name': '${state.name} offline',
      'glyphs': glyphsUrl,
      'sources': {
        'osm': {
          'type': 'vector',
          'url': 'mbtiles://$mbtilesPath',
          'attribution': '© OpenStreetMap contributors',
        },
      },
      'layers': [
        {
          'id': 'background',
          'type': 'background',
          'paint': {'background-color': '#f6f4ee'},
        },
        fill('landcover', 'landcover', '#e5efdf'),
        fill('landuse', 'landuse', '#eff0df', minzoom: 8),
        fill('park', 'park', '#cae6c8', minzoom: 8),
        fill('water', 'water', '#a5d4ec'),
        {
          'id': 'waterways',
          'type': 'line',
          'source': 'osm',
          'source-layer': 'waterway',
          'minzoom': 9,
          'paint': {'line-color': '#94c8e6', 'line-width': 1.1},
        },
        fill('buildings', 'building', '#ded7cc', minzoom: 13),
        {
          'id': 'road-casing',
          'type': 'line',
          'source': 'osm',
          'source-layer': 'transportation',
          'minzoom': 9,
          'paint': {
            'line-color': '#b9b7b1',
            'line-width': [
              'interpolate',
              ['linear'],
              ['zoom'],
              9,
              1.0,
              13,
              3.8,
              17,
              11,
            ],
          },
        },
        {
          'id': 'roads',
          'type': 'line',
          'source': 'osm',
          'source-layer': 'transportation',
          'minzoom': 9,
          'paint': {
            'line-color': '#ffffff',
            'line-width': [
              'interpolate',
              ['linear'],
              ['zoom'],
              9,
              0.7,
              13,
              2.9,
              17,
              9,
            ],
          },
        },
        symbol('water-names', 'water_name', minzoom: 7, size: 11),
        symbol('places', 'place', minzoom: 6, size: 14),
        symbol(
          'road-names',
          'transportation_name',
          minzoom: 12,
          size: 11,
          line: true,
        ),
        symbol('pois', 'poi', minzoom: 14, size: 11),
        symbol('house-numbers', 'housenumber', minzoom: 17, size: 10),
      ],
    });
  }
}
