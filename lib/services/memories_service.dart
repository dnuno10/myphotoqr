import '../core/supabase_client.dart';
import '../models/album.dart';
import '../models/subscription.dart';

class MemoryPhoto {
  const MemoryPhoto({
    required this.id,
    required this.albumId,
    required this.url,
    required this.createdAt,
    this.caption,
    this.isFeatured = false,
  });

  final String id;
  final String albumId;
  final String url;
  final DateTime createdAt;
  final String? caption;
  final bool isFeatured;

  factory MemoryPhoto.fromJson(Map<String, dynamic> json) {
    final thumb = json['thumbnail_url']?.toString();
    return MemoryPhoto(
      id: json['id'].toString(),
      albumId: json['album_id'].toString(),
      url: (thumb != null && thumb.isNotEmpty)
          ? thumb
          : json['file_url'].toString(),
      createdAt: DateTime.parse(json['created_at'].toString()),
      caption: json['caption']?.toString(),
      isFeatured: json['is_featured'] ?? false,
    );
  }
}

class MemoryNote {
  const MemoryNote({
    required this.albumId,
    required this.message,
    required this.createdAt,
  });

  final String albumId;
  final String message;
  final DateTime createdAt;
}

/// Data access for subscription features. Writes are protected by RLS and
/// triggers (see supabase/migrations/*_memories_subscription.sql).
class MemoriesService {
  // ---------------------------------------------------------------- photos

  /// Best photos of the given albums: featured first, then newest.
  Future<List<MemoryPhoto>> highlights(
    List<String> albumIds, {
    int limit = 120,
  }) async {
    if (albumIds.isEmpty) return const [];
    final rows = await supabase
        .from('media_uploads')
        .select('id, album_id, file_url, thumbnail_url, caption, is_featured, created_at')
        .inFilter('album_id', albumIds)
        .eq('type', 'photo')
        .eq('status', 'approved')
        .eq('is_hidden', false)
        .isFilter('deleted_at', null)
        .order('is_featured', ascending: false)
        .order('created_at', ascending: false)
        .limit(limit);

    return (rows as List)
        .map((r) => MemoryPhoto.fromJson(r as Map<String, dynamic>))
        .toList();
  }

  Future<List<MemoryNote>> notes(List<String> albumIds, {int limit = 12}) async {
    if (albumIds.isEmpty) return const [];
    final rows = await supabase
        .from('notes')
        .select('album_id, message, created_at')
        .inFilter('album_id', albumIds)
        .eq('status', 'approved')
        .eq('is_hidden', false)
        .isFilter('deleted_at', null)
        .order('is_featured', ascending: false)
        .order('created_at', ascending: false)
        .limit(limit);

    return (rows as List).map((r) {
      final m = r as Map<String, dynamic>;
      return MemoryNote(
        albumId: m['album_id'].toString(),
        message: m['message'].toString(),
        createdAt: DateTime.parse(m['created_at'].toString()),
      );
    }).toList();
  }

  // ----------------------------------------------------------- collections

  Future<List<AlbumCollection>> collections() async {
    final rows = await supabase
        .from('album_collections')
        .select()
        .order('sort_order')
        .order('created_at');
    return (rows as List)
        .map((r) => AlbumCollection.fromJson(r as Map<String, dynamic>))
        .toList();
  }

  Future<AlbumCollection> createCollection({
    required String userId,
    required String name,
    String? emoji,
    String color = '#2456F5',
  }) async {
    final row = await supabase
        .from('album_collections')
        .insert({
          'user_id': userId,
          'name': name.trim(),
          'emoji': (emoji ?? '').trim().isEmpty ? null : emoji!.trim(),
          'color': color,
        })
        .select()
        .single();
    return AlbumCollection.fromJson(row);
  }

  Future<void> renameCollection(String id, {required String name, String? emoji}) {
    return supabase
        .from('album_collections')
        .update({
          'name': name.trim(),
          'emoji': (emoji ?? '').trim().isEmpty ? null : emoji!.trim(),
          'updated_at': DateTime.now().toIso8601String(),
        })
        .eq('id', id);
  }

  Future<void> deleteCollection(String id) {
    // Albums keep existing; their collection_id is set to null by the FK.
    return supabase.from('album_collections').delete().eq('id', id);
  }

  Future<void> moveAlbumToCollection(String albumId, String? collectionId) {
    return supabase
        .from('albums')
        .update({
          'collection_id': collectionId,
          'updated_at': DateTime.now().toIso8601String(),
        })
        .eq('id', albumId);
  }

  // --------------------------------------------------------------- family

  Future<List<FamilyMember>> familyMembers(String albumId) async {
    final rows = await supabase
        .from('album_family_members')
        .select()
        .eq('album_id', albumId)
        .order('created_at');
    return (rows as List)
        .map((r) => FamilyMember.fromJson(r as Map<String, dynamic>))
        .toList();
  }

  /// Adds the member and sends the invitation email. Returns false if the
  /// member was saved but the email could not be sent.
  Future<bool> inviteFamilyMember({
    required String albumId,
    required String email,
    String? name,
    String? relationship,
  }) async {
    final row = await supabase
        .from('album_family_members')
        .insert({
          'album_id': albumId,
          'email': email.trim().toLowerCase(),
          'name': (name ?? '').trim().isEmpty ? null : name!.trim(),
          'relationship': (relationship ?? '').trim().isEmpty
              ? null
              : relationship!.trim(),
        })
        .select('id')
        .single();
    return resendInvite(row['id'].toString());
  }

  Future<bool> resendInvite(String memberId) async {
    try {
      final res = await supabase.functions.invoke(
        'family-invite',
        body: {'member_id': memberId},
      );
      final data = res.data;
      return data is Map && data['sent'] == true;
    } catch (_) {
      return false;
    }
  }

  Future<void> removeFamilyMember(String memberId) {
    return supabase.from('album_family_members').delete().eq('id', memberId);
  }

  // ---------------------------------------------------- album preferences

  Future<void> setAnniversaryEmails(String albumId, bool enabled) {
    return supabase
        .from('albums')
        .update({
          'anniversary_emails_enabled': enabled,
          'updated_at': DateTime.now().toIso8601String(),
        })
        .eq('id', albumId);
  }

  static final slugPattern = RegExp(r'^[a-z0-9]([a-z0-9-]{1,58}[a-z0-9])$');

  static String normalizeSlug(String value) => value
      .toLowerCase()
      .trim()
      .replaceAll(RegExp(r'[^a-z0-9-]+'), '-')
      .replaceAll(RegExp(r'-+'), '-')
      .replaceAll(RegExp(r'^-|-$'), '');

  Future<bool> isSlugAvailable(String slug, {String? albumId}) async {
    final result = await supabase.rpc(
      'is_album_slug_available',
      params: {'p_slug': slug, 'p_album_id': albumId},
    );
    return result == true;
  }

  Future<Album> updateSlug(String albumId, String slug) async {
    final row = await supabase
        .from('albums')
        .update({
          'slug': slug,
          'updated_at': DateTime.now().toIso8601String(),
        })
        .eq('id', albumId)
        .select()
        .single();
    return Album.fromJson(row);
  }

  // ------------------------------------------------------- availability

  /// True while the plan period lasts or the owner is subscribed.
  Future<bool> isAlbumAvailable(String albumId) async {
    try {
      final result = await supabase.rpc(
        'album_is_available',
        params: {'album_uuid': albumId},
      );
      return result != false;
    } catch (_) {
      // If the check is unavailable, do not block guests; the database
      // trigger still guards inserts.
      return true;
    }
  }
}
