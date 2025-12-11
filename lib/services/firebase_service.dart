import 'dart:io';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';

class FirebaseService {
  // Singleton pattern
  static final FirebaseService _instance = FirebaseService._internal();
  factory FirebaseService() => _instance;
  FirebaseService._internal();

  // Firebase instances
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseStorage _storage = FirebaseStorage.instance;

  // Get current user
  User? get currentUser => _auth.currentUser;
  bool get isLoggedIn => _auth.currentUser != null;
  bool get isAnonymous => _auth.currentUser?.isAnonymous ?? false;

  // Current active chat session ID
  String? _currentChatId;

  // Initialize Firebase
  static Future<void> initialize() async {
    await Firebase.initializeApp();
    print('Firebase initialized successfully!');
  }

  // ========== AUTHENTICATION ==========

  // Sign in anonymously (no login required)
  Future<User?> signInAnonymously() async {
    try {
      final userCredential = await _auth.signInAnonymously();
      print('Signed in anonymously: ${userCredential.user?.uid}');
      return userCredential.user;
    } catch (e) {
      print('Anonymous sign in failed: $e');
      return null;
    }
  }

  // Sign in with email and password
  Future<User?> signInWithEmail(String email, String password) async {
    try {
      final userCredential = await _auth.signInWithEmailAndPassword(
        email: email,
        password: password,
      );
      print('Signed in: ${userCredential.user?.email}');
      return userCredential.user;
    } catch (e) {
      print('Sign in failed: $e');
      return null;
    }
  }

  // Sign up with email and password
  Future<User?> signUpWithEmail(String email, String password) async {
    try {
      final userCredential = await _auth.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );
      print('Account created: ${userCredential.user?.email}');
      return userCredential.user;
    } catch (e) {
      print('Sign up failed: $e');
      return null;
    }
  }

  // Sign out
  Future<void> signOut() async {
    try {
      await _auth.signOut();
      _currentChatId = null; // Clear chat session on logout
      print('Signed out successfully');
    } catch (e) {
      print('Sign out failed: $e');
    }
  }

  // Reset password
  Future<bool> resetPassword(String email) async {
    try {
      await _auth.sendPasswordResetEmail(email: email);
      print('✅ Password reset email sent to $email');
      return true;
    } catch (e) {
      print('❌ Failed to send password reset email: $e');
      return false;
    }
  }

  // Check if user is authenticated
  Future<bool> ensureAuthenticated() async {
    if (currentUser != null) return true;
    
    final user = await signInAnonymously();
    return user != null;
  }

  // ========== USER PROFILE MANAGEMENT ==========

  // Get user profile data
  Future<Map<String, dynamic>?> getUserProfile() async {
    try {
      final user = currentUser;
      if (user == null) return null;

      // Get data from Firestore
      final doc = await _firestore.collection('users').doc(user.uid).get();
      
      if (doc.exists) {
        return {
          'displayName': doc.data()?['displayName'] ?? user.displayName ?? 'Student User',
          'photoURL': doc.data()?['photoURL'] ?? user.photoURL,
          'email': user.email,
        };
      } else {
        // Return basic auth data if no Firestore doc exists
        return {
          'displayName': user.displayName ?? 'Student User',
          'photoURL': user.photoURL,
          'email': user.email,
        };
      }
    } catch (e) {
      print('❌ Error getting user profile: $e');
      return null;
    }
  }

  // Update user profile
  Future<void> updateUserProfile({String? displayName, String? photoURL}) async {
    try {
      final user = currentUser;
      if (user == null) throw Exception('No user logged in');

      // Update Firebase Auth profile
      if (displayName != null) {
        await user.updateDisplayName(displayName);
      }
      if (photoURL != null) {
        await user.updatePhotoURL(photoURL);
      }

      // Update Firestore document
      await _firestore.collection('users').doc(user.uid).set({
        if (displayName != null) 'displayName': displayName,
        if (photoURL != null) 'photoURL': photoURL,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

      print('✅ User profile updated');
    } catch (e) {
      print('❌ Error updating user profile: $e');
      throw e;
    }
  }

  // Get user statistics
  Future<Map<String, dynamic>> getUserStatistics() async {
    try {
      final user = currentUser;
      if (user == null) {
        return {
          'homeworkSubmissions': 0,
          'streakDays': 0,
          'weeklyUsage': {},
        };
      }

      // Get homework submissions
      final homeworkQuery = await _firestore
          .collection('homework')
          .where('userId', isEqualTo: user.uid)
          .get();
      
      final homeworkCount = homeworkQuery.docs.length;

      // Calculate weekly usage
      Map<String, int> weeklyUsage = {};
      final now = DateTime.now();
      
      for (var doc in homeworkQuery.docs) {
        final timestamp = doc.data()['timestamp'] as Timestamp?;
        if (timestamp != null) {
          final date = timestamp.toDate();
          final dateKey = '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
          weeklyUsage[dateKey] = (weeklyUsage[dateKey] ?? 0) + 1;
        }
      }

      // Calculate streak days
      int streakDays = 0;
      DateTime checkDate = DateTime(now.year, now.month, now.day);
      
      while (true) {
        final dateKey = '${checkDate.year}-${checkDate.month.toString().padLeft(2, '0')}-${checkDate.day.toString().padLeft(2, '0')}';
        if (weeklyUsage.containsKey(dateKey) && weeklyUsage[dateKey]! > 0) {
          streakDays++;
          checkDate = checkDate.subtract(Duration(days: 1));
        } else {
          break;
        }
      }

      print('📊 User stats: $homeworkCount submissions, $streakDays day streak');
      return {
        'homeworkSubmissions': homeworkCount,
        'streakDays': streakDays,
        'weeklyUsage': weeklyUsage,
      };
    } catch (e) {
      print('❌ Error getting user statistics: $e');
      return {
        'homeworkSubmissions': 0,
        'streakDays': 0,
        'weeklyUsage': {},
      };
    }
  }

  // ========== FIRESTORE DATABASE - HOMEWORK ==========

  // Save homework submission
  Future<String?> saveHomework({
    required String question,
    required String answer,
    String? imageUrl,
  }) async {
    try {
      // Ensure user is authenticated
      if (currentUser == null) {
        await signInAnonymously();
      }

      if (currentUser == null) {
        throw Exception('Failed to authenticate user');
      }

      final docRef = await _firestore.collection('homework').add({
        'userId': currentUser!.uid,
        'question': question,
        'answer': answer,
        'imageUrl': imageUrl ?? '',
        'timestamp': FieldValue.serverTimestamp(),
        'createdAt': DateTime.now().toIso8601String(),
      });

      print('✅ Homework saved: ${docRef.id}');
      return docRef.id;
    } catch (e) {
      print('❌ Failed to save homework: $e');
      return null;
    }
  }

  // Get user's homework history (Stream for real-time updates)
  Stream<List<Map<String, dynamic>>> getHomeworkHistory() {
    if (currentUser == null) {
      print('⚠️ No user logged in, returning empty stream');
      return Stream.value([]);
    }

    return _firestore
        .collection('homework')
        .where('userId', isEqualTo: currentUser!.uid)
        .orderBy('timestamp', descending: true)
        .limit(50)
        .snapshots()
        .map((snapshot) {
      print('📚 Loaded ${snapshot.docs.length} homework items');
      return snapshot.docs.map((doc) {
        final data = doc.data();
        data['id'] = doc.id;
        return data;
      }).toList();
    }).handleError((error) {
      print('❌ Error in homework stream: $error');
      return <Map<String, dynamic>>[];
    });
  }

  // Get homework history as Future (one-time fetch)
  Future<List<Map<String, dynamic>>> getHomeworkHistoryOnce() async {
    try {
      if (currentUser == null) {
        print('⚠️ No user logged in');
        return [];
      }

      final snapshot = await _firestore
          .collection('homework')
          .where('userId', isEqualTo: currentUser!.uid)
          .orderBy('timestamp', descending: true)
          .limit(50)
          .get();

      print('📚 Loaded ${snapshot.docs.length} homework items');
      return snapshot.docs.map((doc) {
        final data = doc.data();
        data['id'] = doc.id;
        return data;
      }).toList();
    } catch (e) {
      print('❌ Failed to load homework history: $e');
      return [];
    }
  }

  // Get single homework by ID
  Future<Map<String, dynamic>?> getHomeworkById(String homeworkId) async {
    try {
      if (currentUser == null) return null;

      final doc = await _firestore.collection('homework').doc(homeworkId).get();
      
      if (!doc.exists) {
        print('⚠️ Homework not found: $homeworkId');
        return null;
      }

      final data = doc.data();
      if (data == null) return null;

      // Verify ownership
      if (data['userId'] != currentUser!.uid) {
        print('⚠️ Unauthorized access attempt to homework: $homeworkId');
        return null;
      }

      data['id'] = doc.id;
      return data;
    } catch (e) {
      print('❌ Failed to get homework: $e');
      return null;
    }
  }

  // Update homework
  Future<bool> updateHomework(String homeworkId, {
    String? question,
    String? answer,
  }) async {
    try {
      if (currentUser == null) return false;

      final updates = <String, dynamic>{};
      if (question != null) updates['question'] = question;
      if (answer != null) updates['answer'] = answer;

      if (updates.isEmpty) return false;

      await _firestore.collection('homework').doc(homeworkId).update(updates);
      print('✅ Homework updated: $homeworkId');
      return true;
    } catch (e) {
      print('❌ Failed to update homework: $e');
      return false;
    }
  }

  // Delete homework
  Future<bool> deleteHomework(String homeworkId) async {
    try {
      if (currentUser == null) {
        print('⚠️ No user logged in');
        return false;
      }

      await _firestore.collection('homework').doc(homeworkId).delete();
      print('✅ Homework deleted: $homeworkId');
      return true;
    } catch (e) {
      print('❌ Failed to delete homework: $e');
      return false;
    }
  }

  // Delete all homework for current user
  Future<bool> deleteAllHomework() async {
    try {
      if (currentUser == null) return false;

      final snapshot = await _firestore
          .collection('homework')
          .where('userId', isEqualTo: currentUser!.uid)
          .get();

      final batch = _firestore.batch();
      for (var doc in snapshot.docs) {
        batch.delete(doc.reference);
        
        // Delete associated image if exists
        final data = doc.data();
        final imageUrl = data['imageUrl'] as String?;
        if (imageUrl != null && imageUrl.isNotEmpty) {
          try {
            await deleteImage(imageUrl);
          } catch (e) {
            print('⚠️ Failed to delete image for ${doc.id}: $e');
          }
        }
      }

      await batch.commit();
      print('✅ All homework deleted (${snapshot.docs.length} items)');
      return true;
    } catch (e) {
      print('❌ Failed to delete all homework: $e');
      return false;
    }
  }

  // Search homework
  Future<List<Map<String, dynamic>>> searchHomework(String query) async {
    try {
      if (currentUser == null) return [];
      if (query.trim().isEmpty) return [];

      // Note: Firestore doesn't support full-text search
      // This gets all homework and filters on client side
      final snapshot = await _firestore
          .collection('homework')
          .where('userId', isEqualTo: currentUser!.uid)
          .orderBy('timestamp', descending: true)
          .get();

      final lowerQuery = query.toLowerCase();
      final results = snapshot.docs.where((doc) {
        final data = doc.data();
        final question = (data['question'] as String? ?? '').toLowerCase();
        final answer = (data['answer'] as String? ?? '').toLowerCase();
        return question.contains(lowerQuery) || answer.contains(lowerQuery);
      }).map((doc) {
        final data = doc.data();
        data['id'] = doc.id;
        return data;
      }).toList();

      print('🔍 Search results: ${results.length} items for "$query"');
      return results;
    } catch (e) {
      print('❌ Search failed: $e');
      return [];
    }
  }

  // ========== FIRESTORE DATABASE - CHATBOT ==========

  // Create a new chat session with title
  Future<String?> createChatSession() async {
    if (currentUser == null) return null;

    try {
      final docRef = await _firestore
          .collection('users')
          .doc(currentUser!.uid)
          .collection('chat_sessions')
          .add({
        'title': 'New Chat',
        'createdAt': FieldValue.serverTimestamp(),
        'lastMessageAt': FieldValue.serverTimestamp(),
        'messageCount': 0,
      });

      _currentChatId = docRef.id;
      print('💬 New chat session created: $_currentChatId');
      return docRef.id;
    } catch (e) {
      print('❌ Error creating chat session: $e');
      return null;
    }
  }

  // Update chat title based on first user message
  Future<void> updateChatTitle(String chatId, String title) async {
    if (currentUser == null) return;

    try {
      // Truncate title to 50 characters
      final truncatedTitle = title.length > 50 
          ? '${title.substring(0, 47)}...' 
          : title;

      await _firestore
          .collection('users')
          .doc(currentUser!.uid)
          .collection('chat_sessions')
          .doc(chatId)
          .update({
        'title': truncatedTitle,
        'lastMessageAt': FieldValue.serverTimestamp(),
      });
      print('✏️ Chat title updated: $truncatedTitle');
    } catch (e) {
      print('❌ Error updating chat title: $e');
    }
  }

  // Save a message to current chat session
  Future<void> saveChatMessage({
    required String text,
    required bool isUser,
    required DateTime timestamp,
    bool isFirstUserMessage = false,
  }) async {
    if (currentUser == null || _currentChatId == null) {
      print('⚠️ Cannot save message: userId=${currentUser?.uid}, chatId=$_currentChatId');
      return;
    }

    try {
      print('💾 Saving message to Firestore...');
      print('   User ID: ${currentUser!.uid}');
      print('   Chat ID: $_currentChatId');
      print('   Message: ${text.substring(0, text.length > 50 ? 50 : text.length)}...');
      print('   Is User: $isUser');
      
      // Save message
      final messageRef = await _firestore
          .collection('users')
          .doc(currentUser!.uid)
          .collection('chat_sessions')
          .doc(_currentChatId)
          .collection('messages')
          .add({
        'text': text,
        'isUser': isUser,
        'timestamp': Timestamp.fromDate(timestamp),
        'createdAt': FieldValue.serverTimestamp(),
      });
      
      print('✅ Message saved with ID: ${messageRef.id}');

      // Update session metadata
      final sessionRef = _firestore
          .collection('users')
          .doc(currentUser!.uid)
          .collection('chat_sessions')
          .doc(_currentChatId);

      await sessionRef.update({
        'lastMessageAt': FieldValue.serverTimestamp(),
        'messageCount': FieldValue.increment(1),
      });
      
      print('✅ Session metadata updated');

      // If this is the first user message, update the title
      if (isUser && isFirstUserMessage) {
        print('📝 Updating chat title with first user message...');
        await updateChatTitle(_currentChatId!, text);
      }

      print('💾 Message saved to chat $_currentChatId');
    } catch (e) {
      print('❌ Error saving message: $e');
      print('   Stack trace: ${StackTrace.current}');
    }
  }

  // Load messages from a specific chat session
  Future<List<Map<String, dynamic>>> loadChatMessages(String chatId) async {
    if (currentUser == null) return [];

    try {
      _currentChatId = chatId;

      final querySnapshot = await _firestore
          .collection('users')
          .doc(currentUser!.uid)
          .collection('chat_sessions')
          .doc(chatId)
          .collection('messages')
          .orderBy('timestamp', descending: false)
          .get();

      return querySnapshot.docs.map((doc) {
        final data = doc.data();
        return {
          'id': doc.id,
          'text': data['text'] as String,
          'isUser': data['isUser'] as bool,
          'timestamp': (data['timestamp'] as Timestamp).toDate(),
        };
      }).toList();
    } catch (e) {
      print('❌ Error loading chat messages: $e');
      return [];
    }
  }

  // Get all chat sessions for user
  Future<List<Map<String, dynamic>>> getAllChatSessions() async {
    if (currentUser == null) return [];

    try {
      final querySnapshot = await _firestore
          .collection('users')
          .doc(currentUser!.uid)
          .collection('chat_sessions')
          .orderBy('lastMessageAt', descending: true)
          .get();

      return querySnapshot.docs.map((doc) {
        final data = doc.data();
        return {
          'id': doc.id,
          'title': data['title'] as String,
          'messageCount': data['messageCount'] as int? ?? 0,
          'lastMessageAt': data['lastMessageAt'] != null
              ? (data['lastMessageAt'] as Timestamp).toDate()
              : DateTime.now(),
        };
      }).toList();
    } catch (e) {
      print('❌ Error loading chat sessions: $e');
      return [];
    }
  }

  // Get or create active chat session
  Future<String?> getOrCreateActiveChatSession() async {
    if (currentUser == null) return null;

    // If we already have an active session, return it
    if (_currentChatId != null) return _currentChatId;

    // Check if there's a recent session (less than 24 hours old)
    try {
      final querySnapshot = await _firestore
          .collection('users')
          .doc(currentUser!.uid)
          .collection('chat_sessions')
          .orderBy('lastMessageAt', descending: true)
          .limit(1)
          .get();

      if (querySnapshot.docs.isNotEmpty) {
        final doc = querySnapshot.docs.first;
        final data = doc.data();
        final lastMessageAt = data['lastMessageAt'] as Timestamp?;
        
        if (lastMessageAt != null) {
          final hoursSinceLastMessage = 
              DateTime.now().difference(lastMessageAt.toDate()).inHours;
          
          // If last message was less than 24 hours ago, use this session
          if (hoursSinceLastMessage < 24) {
            _currentChatId = doc.id;
            return doc.id;
          }
        }
      }

      // Otherwise create new session
      return await createChatSession();
    } catch (e) {
      print('❌ Error getting active session: $e');
      return await createChatSession();
    }
  }

  // Delete a chat session and all its messages
  Future<void> deleteChatSession(String chatId) async {
    if (currentUser == null) return;

    try {
      // Delete all messages first
      final messagesSnapshot = await _firestore
          .collection('users')
          .doc(currentUser!.uid)
          .collection('chat_sessions')
          .doc(chatId)
          .collection('messages')
          .get();

      final batch = _firestore.batch();
      for (var doc in messagesSnapshot.docs) {
        batch.delete(doc.reference);
      }
      await batch.commit();

      // Delete the session
      await _firestore
          .collection('users')
          .doc(currentUser!.uid)
          .collection('chat_sessions')
          .doc(chatId)
          .delete();

      if (_currentChatId == chatId) {
        _currentChatId = null;
      }

      print('🗑️ Chat session deleted: $chatId');
    } catch (e) {
      print('❌ Error deleting chat session: $e');
    }
  }

  // Set current chat session
  void setCurrentChatId(String chatId) {
    _currentChatId = chatId;
  }

  // Get current chat ID
  String? getCurrentChatId() {
    return _currentChatId;
  }

  // Start new chat (reset current session)
  void startNewChat() {
    _currentChatId = null;
  }

  // ========== FIREBASE STORAGE ==========

  // Upload image to Firebase Storage
  Future<String?> uploadImage(String filePath, String fileName) async {
    try {
      final file = await File(filePath).readAsBytes();
      final ref = _storage.ref().child('homework_images/$fileName');
      
      // Add metadata
      final metadata = SettableMetadata(
        contentType: 'image/jpeg',
        customMetadata: {
          'uploadedBy': currentUser?.uid ?? 'unknown',
          'uploadedAt': DateTime.now().toIso8601String(),
        },
      );
      
      await ref.putData(file, metadata);
      final downloadUrl = await ref.getDownloadURL();
      
      print('✅ Image uploaded: $downloadUrl');
      return downloadUrl;
    } catch (e) {
      print('❌ Failed to upload image: $e');
      return null;
    }
  }

  // Delete image from Firebase Storage
  Future<bool> deleteImage(String imageUrl) async {
    try {
      if (imageUrl.isEmpty) {
        print('⚠️ Empty image URL, skipping delete');
        return true;
      }

      final ref = _storage.refFromURL(imageUrl);
      await ref.delete();
      print('✅ Image deleted: $imageUrl');
      return true;
    } catch (e) {
      print('❌ Failed to delete image: $e');
      // Don't throw error if image doesn't exist
      if (e.toString().contains('object-not-found')) {
        print('⚠️ Image already deleted or not found');
        return true;
      }
      return false;
    }
  }

  // Get image metadata
  Future<Map<String, dynamic>?> getImageMetadata(String imageUrl) async {
    try {
      final ref = _storage.refFromURL(imageUrl);
      final metadata = await ref.getMetadata();
      
      return {
        'name': metadata.name,
        'bucket': metadata.bucket,
        'contentType': metadata.contentType,
        'size': metadata.size,
        'created': metadata.timeCreated,
        'updated': metadata.updated,
      };
    } catch (e) {
      print('❌ Failed to get image metadata: $e');
      return null;
    }
  }

  // ========== ANALYTICS & TRACKING ==========

  // Track homework submission
  Future<void> trackHomeworkSubmission() async {
    try {
      await _firestore.collection('analytics').add({
        'userId': currentUser?.uid ?? 'anonymous',
        'action': 'homework_submitted',
        'timestamp': FieldValue.serverTimestamp(),
        'platform': Platform.operatingSystem,
      });
      print('📊 Homework submission tracked');
    } catch (e) {
      print('❌ Failed to track submission: $e');
    }
  }

  // Track user action
  Future<void> trackAction(String action, {Map<String, dynamic>? data}) async {
    try {
      await _firestore.collection('analytics').add({
        'userId': currentUser?.uid ?? 'anonymous',
        'action': action,
        'data': data ?? {},
        'timestamp': FieldValue.serverTimestamp(),
        'platform': Platform.operatingSystem,
      });
      print('📊 Action tracked: $action');
    } catch (e) {
      print('❌ Failed to track action: $e');
    }
  }

  // Get usage statistics
  Future<Map<String, int>> getStatistics() async {
    try {
      if (currentUser == null) {
        print('⚠️ No user logged in');
        return {};
      }

      final snapshot = await _firestore
          .collection('homework')
          .where('userId', isEqualTo: currentUser!.uid)
          .get();

      final now = DateTime.now();
      
      return {
        'totalSubmissions': snapshot.docs.length,
        'thisWeek': snapshot.docs.where((doc) {
          final timestamp = doc.data()['timestamp'] as Timestamp?;
          if (timestamp == null) return false;
          final date = timestamp.toDate();
          final weekAgo = now.subtract(Duration(days: 7));
          return date.isAfter(weekAgo);
        }).length,
        'thisMonth': snapshot.docs.where((doc) {
          final timestamp = doc.data()['timestamp'] as Timestamp?;
          if (timestamp == null) return false;
          final date = timestamp.toDate();
          return date.year == now.year && date.month == now.month;
        }).length,
        'today': snapshot.docs.where((doc) {
          final timestamp = doc.data()['timestamp'] as Timestamp?;
          if (timestamp == null) return false;
          final date = timestamp.toDate();
          return date.year == now.year && 
                 date.month == now.month && 
                 date.day == now.day;
        }).length,
      };
    } catch (e) {
      print('❌ Failed to get statistics: $e');
      return {};
    }
  }

  // Get detailed analytics
  Future<Map<String, dynamic>> getDetailedAnalytics() async {
    try {
      if (currentUser == null) return {};

      await _firestore
          .collection('homework')
          .where('userId', isEqualTo: currentUser!.uid)
          .get();

      final chatSnapshot = await _firestore
          .collection('users')
          .doc(currentUser!.uid)
          .collection('chat_sessions')
          .get();

      final stats = await getStatistics();

      return {
        ...stats,
        'totalChats': chatSnapshot.docs.length,
        'averageHomeworkPerWeek': stats['totalSubmissions']! > 0 
            ? (stats['totalSubmissions']! / 52).ceil() 
            : 0,
      };
    } catch (e) {
      print('❌ Failed to get detailed analytics: $e');
      return {};
    }
  }

  // ========== UTILITY METHODS ==========

  // Clear all user data (for account deletion)
  Future<bool> clearAllUserData() async {
    try {
      if (currentUser == null) return false;

      // Delete all homework
      await deleteAllHomework();

      // Delete all chat sessions
      final chatSessions = await getAllChatSessions();
      for (var session in chatSessions) {
        await deleteChatSession(session['id']);
      }

      print('✅ All user data cleared');
      return true;
    } catch (e) {
      print('❌ Failed to clear user data: $e');
      return false;
    }
  }

  // Check service health
  Future<bool> checkServiceHealth() async {
    try {
      // Try to read from Firestore
      await _firestore.collection('_health_check').limit(1).get();
      print('✅ Firebase service is healthy');
      return true;
    } catch (e) {
      print('❌ Firebase service health check failed: $e');
      return false;
    }
  }

  Future uploadProfileImage(String path, String fileName) async {}
}

Future<String?> uploadProfileImage(String filePath, String fileName, dynamic currentUser) async {
  try {
    final file = await File(filePath).readAsBytes();
    var _storage;
    final ref = _storage.ref().child('profile_images/$fileName');
    
    // Add metadata
    final metadata = SettableMetadata(
      contentType: 'image/jpeg',
      customMetadata: {
        'uploadedBy': currentUser?.uid ?? 'unknown',
        'uploadedAt': DateTime.now().toIso8601String(),
      },
    );
    
    await ref.putData(file, metadata);
    final downloadUrl = await ref.getDownloadURL();
    
    print('✅ Profile image uploaded: $downloadUrl');
    return downloadUrl;
  } catch (e) {
    print('❌ Failed to upload profile image: $e');
    return null;
  }
}