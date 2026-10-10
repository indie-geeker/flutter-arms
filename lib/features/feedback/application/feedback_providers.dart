import 'package:flutter_arms/features/feedback/data/datasources/retrofit_feedback_remote_datasource.dart';
import 'package:flutter_arms/features/feedback/data/repositories/feedback_repository_impl.dart';
import 'package:flutter_arms/features/feedback/domain/repositories/feedback_repository.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'feedback_providers.g.dart';

@Riverpod(keepAlive: true)
FeedbackRepository feedbackRepository(Ref ref) {
  return FeedbackRepositoryImpl(ref.read(feedbackRemoteDataSourceProvider));
}
