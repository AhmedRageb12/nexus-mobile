import 'package:material_ui/material_ui.dart';
import 'package:nexus/models/community_message.dart';
import 'package:nexus/utils/app_theme.dart';
import 'package:nexus/utils/inline_image.dart';

class MessageBubble extends StatelessWidget {
  const MessageBubble({
    required this.message,
    required this.currentUserId,
    this.recipientId,
    this.showAuthor = false,
    this.isModerator = false,
    this.onEdit,
    this.onDelete,
    super.key,
  });

  final CommunityMessage message;
  final String currentUserId;
  final String? recipientId;
  final bool showAuthor;
  final bool isModerator;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final mine = message.senderId == currentUserId;
    final canManage = mine || isModerator;
    final seen = recipientId != null && message.readBy.contains(recipientId);
    final delivered =
        recipientId != null && message.deliveredTo.contains(recipientId);
    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.sizeOf(context).width * .78,
        ),
        child: Container(
          margin: const EdgeInsets.symmetric(vertical: 4, horizontal: 13),
          padding: const EdgeInsets.fromLTRB(13, 9, 13, 7),
          decoration: BoxDecoration(
            color: mine ? violet : Colors.white,
            borderRadius: BorderRadius.only(
              topLeft: const Radius.circular(17),
              topRight: const Radius.circular(17),
              bottomLeft: Radius.circular(mine ? 17 : 5),
              bottomRight: Radius.circular(mine ? 5 : 17),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (showAuthor && !mine)
                Padding(
                  padding: const EdgeInsets.only(bottom: 3),
                  child: Text(
                    '@${message.senderUsername}',
                    style: const TextStyle(
                      color: violet,
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              if (message.imageUrl != null && message.imageUrl!.isNotEmpty)
                Padding(
                  padding: EdgeInsets.only(
                    bottom: message.text.isEmpty ? 3 : 7,
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: _messageImage(message.imageUrl!),
                  ),
                ),
              if (message.text.isNotEmpty)
                Text(
                  message.text,
                  style: TextStyle(
                    color: mine ? Colors.white : ink,
                    fontSize: 13,
                    height: 1.35,
                  ),
                ),
              const SizedBox(height: 4),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    _time(message.sentAt),
                    style: TextStyle(
                      color: mine
                          ? Colors.white.withValues(alpha: .72)
                          : mutedInk,
                      fontSize: 9,
                    ),
                  ),
                  if (message.editedAt != null) ...[
                    const SizedBox(width: 5),
                    Text(
                      'Edited',
                      style: TextStyle(
                        color: mine
                            ? Colors.white.withValues(alpha: .72)
                            : mutedInk,
                        fontSize: 9,
                      ),
                    ),
                  ],
                  if (mine && recipientId != null) ...[
                    const SizedBox(width: 5),
                    Text(
                      seen
                          ? 'Seen'
                          : delivered
                          ? 'Delivered'
                          : 'Sent',
                      style: TextStyle(
                        color: mine
                            ? Colors.white.withValues(alpha: .75)
                            : mutedInk,
                        fontSize: 9,
                      ),
                    ),
                  ],
                  if (canManage && onEdit != null && onDelete != null)
                    PopupMenuButton<String>(
                      tooltip: 'Message options',
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(
                        minWidth: 42,
                        minHeight: 36,
                      ),
                      iconSize: 16,
                      icon: Icon(
                        Icons.more_horiz_rounded,
                        color: mine ? Colors.white70 : mutedInk,
                      ),
                      onSelected: (action) {
                        if (action == 'edit') onEdit!();
                        if (action == 'delete') onDelete!();
                      },
                      itemBuilder: (context) => const [
                        PopupMenuItem(
                          value: 'edit',
                          child: Text('Edit message'),
                        ),
                        PopupMenuItem(
                          value: 'delete',
                          child: Text('Delete message'),
                        ),
                      ],
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _time(DateTime value) {
    final hour = value.hour % 12 == 0 ? 12 : value.hour % 12;
    final minute = value.minute.toString().padLeft(2, '0');
    final period = value.hour < 12 ? 'AM' : 'PM';
    return '$hour:$minute $period';
  }

  Widget _messageImage(String source) {
    try {
      if (InlineImageData.isInline(source)) {
        return Image.memory(
          InlineImageData.decode(source),
          width: 220,
          height: 190,
          fit: BoxFit.cover,
          errorBuilder: _messageImageError,
        );
      }
      return Image.network(
        source,
        width: 220,
        height: 190,
        fit: BoxFit.cover,
        errorBuilder: _messageImageError,
      );
    } on FormatException {
      return _brokenImage();
    }
  }

  Widget _messageImageError(
    BuildContext context,
    Object error,
    StackTrace? stackTrace,
  ) => _brokenImage();

  Widget _brokenImage() => const SizedBox(
    width: 220,
    height: 100,
    child: Center(child: Icon(Icons.broken_image_outlined)),
  );
}
