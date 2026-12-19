// ignore_for_file: prefer_const_constructors, prefer_const_literals_to_create_immutables
import 'dart:async';
import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import '../network/api.dart';
import '../network/places_repository.dart';
import '../ui/ui.dart';

String _newSession() {
  const chars =
      'abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789';
  final r = math.Random.secure();
  return String.fromCharCodes(
      [for (var i = 0; i < 32; i++) chars.codeUnitAt(r.nextInt(chars.length))]);
}

/// A search box for addresses. As the person types, places that match are listed under it, and picking one hands back
/// the whole address. Streets, estates and buildings are found; a person can always ignore it and type the address.
class PlaceSearchBox extends StatefulWidget {
  const PlaceSearchBox(
      {super.key, required this.country, required this.onPicked});

  /// The two-letter code of the country to search in, read each time a search starts.
  final String Function() country;
  final ValueChanged<PlaceHit> onPicked;

  @override
  State<PlaceSearchBox> createState() => _PlaceSearchBoxState();
}

class _PlaceSearchBoxState extends State<PlaceSearchBox> {
  final box = TextEditingController();
  Timer? timer;
  int ticket = 0;
  bool busy = false;
  List<PlaceHit> hits = [];
  String attribution = '';
  String? note;
  String session = _newSession();

  @override
  void dispose() {
    timer?.cancel();
    box.dispose();
    super.dispose();
  }

  void changed(String value) {
    timer?.cancel();
    final q = value.trim();
    if (q.length < 3) {
      ticket++;
      setState(() {
        hits = [];
        busy = false;
        note = null;
      });
      return;
    }
    setState(() => note = null);
    timer = Timer(Duration(milliseconds: 350), () => search(q));
  }

  Future<void> search(String q) async {
    final mine = ++ticket;
    setState(() => busy = true);
    try {
      final r =
          await PlacesRepository.search(q, widget.country(), session: session);
      if (!mounted || mine != ticket) return;
      setState(() {
        hits = r.hits;
        attribution = r.attribution;
        busy = false;
        note = r.hits.isEmpty
            ? 'No places found. You can type the address yourself below.'
            : null;
      });
    } catch (e) {
      if (!mounted || mine != ticket) return;
      setState(() {
        hits = [];
        busy = false;
        note = Api.message(e);
      });
    }
  }

  Future<void> pick(PlaceHit hit) async {
    timer?.cancel();
    ticket++;
    var full = hit;
    if (!hit.complete) {
      setState(() => busy = true);
      try {
        full = await PlacesRepository.details(hit.id, session: session);
      } catch (e) {
        if (mounted) {
          setState(() {
            busy = false;
            note = Api.message(e);
          });
        }
        return;
      }
    }
    if (!mounted) return;
    box.clear();
    setState(() {
      hits = [];
      busy = false;
      note = null;
      session = _newSession();
    });
    widget.onPicked(full);
  }

  @override
  Widget build(BuildContext context) =>
      Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        TextField(
          controller: box,
          onChanged: changed,
          textInputAction: TextInputAction.search,
          decoration: InputDecoration(
            labelText: 'Search for your address',
            hintText: 'Start typing a street, estate or building',
            prefixIcon: Icon(Icons.travel_explore),
            suffixIcon: busy
                ? Padding(
                    padding: EdgeInsets.all(14),
                    child: SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2)))
                : (box.text.isEmpty
                    ? null
                    : IconButton(
                        tooltip: 'Clear',
                        icon: Icon(Icons.close),
                        onPressed: () {
                          box.clear();
                          changed('');
                        })),
          ),
        ),
        if (hits.isNotEmpty)
          Container(
            margin: EdgeInsets.only(top: 8),
            decoration: BoxDecoration(
                color: surface,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: inkLine)),
            clipBehavior: Clip.antiAlias,
            child: Column(children: [
              for (var i = 0; i < hits.length; i++) ...[
                if (i > 0) Divider(height: 1, thickness: 1, color: inkLine),
                InkWell(
                  onTap: () => pick(hits[i]),
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                    child: Row(children: [
                      Icon(Icons.place_outlined, color: inkMuted),
                      SizedBox(width: 12),
                      Expanded(
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(hits[i].title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w700,
                                      color: strong)),
                              if (hits[i].subtitle.isNotEmpty)
                                Text(hits[i].subtitle,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                        fontSize: 13, color: inkMuted)),
                            ]),
                      ),
                    ]),
                  ),
                ),
              ],
              if (attribution.isNotEmpty)
                Container(
                  color: tint,
                  padding: EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                  alignment: Alignment.centerRight,
                  child: Text(attribution,
                      style: TextStyle(fontSize: 11.5, color: inkMuted)),
                ),
            ]),
          ),
        if (note != null)
          Padding(
            padding: EdgeInsets.fromLTRB(6, 8, 6, 0),
            child: Text(note!,
                style: TextStyle(fontSize: 13, height: 1.35, color: inkMuted)),
          ),
      ]);
}
