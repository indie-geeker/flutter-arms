import 'package:flutter_arms/features/feedback/domain/entities/faq_item.dart';
import 'package:flutter_arms/features/feedback/domain/entities/feedback_draft.dart';
import 'package:flutter_arms/features/feedback/domain/entities/feedback_ticket.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('feedback domain entities', () {
    test('FaqItem includes every field in value equality', () {
      const item = FaqItem(
        id: 'faq-1',
        question: 'How do I send feedback?',
        answer: 'Open Help & Feedback from Profile.',
      );
      const same = FaqItem(
        id: 'faq-1',
        question: 'How do I send feedback?',
        answer: 'Open Help & Feedback from Profile.',
      );

      expect(item, same);
      expect(item.hashCode, same.hashCode);
      expect(
        item,
        isNot(
          const FaqItem(
            id: 'faq-2',
            question: 'How do I send feedback?',
            answer: 'Open Help & Feedback from Profile.',
          ),
        ),
      );
      expect(
        item,
        isNot(
          const FaqItem(
            id: 'faq-1',
            question: 'Where can I send feedback?',
            answer: 'Open Help & Feedback from Profile.',
          ),
        ),
      );
      expect(
        item,
        isNot(
          const FaqItem(
            id: 'faq-1',
            question: 'How do I send feedback?',
            answer: 'Contact support.',
          ),
        ),
      );
    });

    test('FeedbackDraft includes every field in value equality', () {
      const draft = FeedbackDraft(
        category: FeedbackCategory.suggestion,
        message: 'Please add a compact layout.',
      );
      const same = FeedbackDraft(
        category: FeedbackCategory.suggestion,
        message: 'Please add a compact layout.',
      );

      expect(draft, same);
      expect(draft.hashCode, same.hashCode);
      expect(
        draft,
        isNot(
          const FeedbackDraft(
            category: FeedbackCategory.bug,
            message: 'Please add a compact layout.',
          ),
        ),
      );
      expect(
        draft,
        isNot(
          const FeedbackDraft(
            category: FeedbackCategory.suggestion,
            message: 'Please add a spacious layout.',
          ),
        ),
      );
    });

    test('FeedbackTicket includes every field in value equality', () {
      final createdAt = DateTime.utc(2026, 7, 16, 12);
      final ticket = FeedbackTicket(
        id: 'ticket-1',
        category: FeedbackCategory.bug,
        message: 'The page does not load.',
        status: FeedbackStatus.reviewing,
        createdAt: createdAt,
        reply: 'We are investigating.',
      );
      final same = FeedbackTicket(
        id: 'ticket-1',
        category: FeedbackCategory.bug,
        message: 'The page does not load.',
        status: FeedbackStatus.reviewing,
        createdAt: DateTime.utc(2026, 7, 16, 12),
        reply: 'We are investigating.',
      );

      expect(ticket, same);
      expect(ticket.hashCode, same.hashCode);
      expect(
        ticket,
        isNot(
          FeedbackTicket(
            id: 'ticket-2',
            category: FeedbackCategory.bug,
            message: 'The page does not load.',
            status: FeedbackStatus.reviewing,
            createdAt: createdAt,
            reply: 'We are investigating.',
          ),
        ),
      );
      expect(
        ticket,
        isNot(
          FeedbackTicket(
            id: 'ticket-1',
            category: FeedbackCategory.suggestion,
            message: 'The page does not load.',
            status: FeedbackStatus.reviewing,
            createdAt: createdAt,
            reply: 'We are investigating.',
          ),
        ),
      );
      expect(
        ticket,
        isNot(
          FeedbackTicket(
            id: 'ticket-1',
            category: FeedbackCategory.bug,
            message: 'The page loads slowly.',
            status: FeedbackStatus.reviewing,
            createdAt: createdAt,
            reply: 'We are investigating.',
          ),
        ),
      );
      expect(
        ticket,
        isNot(
          FeedbackTicket(
            id: 'ticket-1',
            category: FeedbackCategory.bug,
            message: 'The page does not load.',
            status: FeedbackStatus.resolved,
            createdAt: createdAt,
            reply: 'We are investigating.',
          ),
        ),
      );
      expect(
        ticket,
        isNot(
          FeedbackTicket(
            id: 'ticket-1',
            category: FeedbackCategory.bug,
            message: 'The page does not load.',
            status: FeedbackStatus.reviewing,
            createdAt: DateTime.utc(2026, 7, 17, 12),
            reply: 'We are investigating.',
          ),
        ),
      );
      expect(
        ticket,
        isNot(
          FeedbackTicket(
            id: 'ticket-1',
            category: FeedbackCategory.bug,
            message: 'The page does not load.',
            status: FeedbackStatus.reviewing,
            createdAt: createdAt,
          ),
        ),
      );
    });

    test('feedback enums expose the supported values', () {
      expect(FeedbackCategory.values, [
        FeedbackCategory.bug,
        FeedbackCategory.suggestion,
        FeedbackCategory.other,
      ]);
      expect(FeedbackStatus.values, [
        FeedbackStatus.submitted,
        FeedbackStatus.reviewing,
        FeedbackStatus.resolved,
        FeedbackStatus.closed,
      ]);
    });
  });
}
