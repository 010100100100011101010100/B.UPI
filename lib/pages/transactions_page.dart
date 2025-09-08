import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';

import '../app_state.dart';
import '../models.dart';

class TransactionsPage extends StatelessWidget {
  const TransactionsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final txs = [...state.transactions]..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: theme.colorScheme.background,
      appBar: AppBar(
        title: const Text('Transactions'),
        backgroundColor: theme.colorScheme.primary,
        foregroundColor: Colors.white,
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.filter_list),
            onPressed: () => _showFilterDialog(context),
            tooltip: 'Filter transactions',
          ),
        ],
      ),
      body: txs.isEmpty ? _buildEmptyState(context, theme) : _buildTransactionsList(context, txs, state, theme),
    );
  }

  Widget _buildEmptyState(BuildContext context, ThemeData theme) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: theme.colorScheme.primary.withOpacity(0.1),
                borderRadius: BorderRadius.circular(50),
              ),
              child: Icon(
                Icons.receipt_long,
                size: 64,
                color: theme.colorScheme.primary,
              ),
            ),
            const SizedBox(height: 24),
            Text(
              'No Transactions Yet',
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Your payment history will appear here once you start making transactions.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: Colors.grey[600],
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            ElevatedButton.icon(
              onPressed: () => Navigator.pop(context),
              icon: const Icon(Icons.qr_code_scanner),
              label: const Text('Make First Payment'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTransactionsList(BuildContext context, List<Tx> txs, AppState state, ThemeData theme) {
    return CustomScrollView(
      slivers: [
        // Summary Card
        SliverToBoxAdapter(
          child: Container(
            margin: const EdgeInsets.all(16),
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  theme.colorScheme.primary,
                  theme.colorScheme.primary.withOpacity(0.8),
                ],
              ),
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                  color: theme.colorScheme.primary.withOpacity(0.3),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Transaction Summary',
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    _buildSummaryItem(
                      'Total Transactions',
                      '${txs.length}',
                      Icons.receipt,
                      Colors.white,
                    ),
                    _buildSummaryItem(
                      'Completed',
                      '${txs.where((tx) => tx.status == 'COMPLETED').length}',
                      Icons.check_circle,
                      const Color(0xFF00C851),
                    ),
                    _buildSummaryItem(
                      'Pending',
                      '${txs.where((tx) => tx.status == 'PROCESSING').length}',
                      Icons.schedule,
                      const Color(0xFFFFBB33),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        
        // Transactions List
        SliverList(
          delegate: SliverChildBuilderDelegate(
            (context, index) {
              final tx = txs[index];
              return _buildTransactionCard(context, tx, state, theme);
            },
            childCount: txs.length,
          ),
        ),
        
        // Bottom padding
        const SliverToBoxAdapter(
          child: SizedBox(height: 20),
        ),
      ],
    );
  }

  Widget _buildSummaryItem(String label, String value, IconData icon, Color color) {
    return Column(
      children: [
        Icon(icon, color: color, size: 24),
        const SizedBox(height: 8),
        Text(
          value,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 20,
            fontWeight: FontWeight.bold,
          ),
        ),
        Text(
          label,
          style: const TextStyle(
            color: Colors.white70,
            fontSize: 12,
          ),
        ),
      ],
    );
  }

  Widget _buildTransactionCard(BuildContext context, Tx tx, AppState state, ThemeData theme) {
    final isPayVendor = tx.type == TxType.payVendor;
    final statusColor = _getStatusColor(tx.status);
    final formattedDate = _formatDate(tx.createdAt);
    
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.all(16),
        leading: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: isPayVendor 
                ? const Color(0xFF4A90E2).withOpacity(0.1)
                : const Color(0xFFF7931A).withOpacity(0.1),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(
            isPayVendor ? Icons.payment : Icons.account_balance_wallet,
            color: isPayVendor ? const Color(0xFF4A90E2) : const Color(0xFFF7931A),
            size: 24,
          ),
        ),
        title: Text(
          isPayVendor ? 'Payment to ${tx.vendorName ?? 'Vendor'}' : 'Bitcoin Cash Out',
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 4),
            Text(
              isPayVendor 
                  ? (tx.vpa ?? 'Unknown UPI')
                  : 'To: ${tx.btcAddress ?? 'Unknown Address'}',
              style: theme.textTheme.bodySmall?.copyWith(
                color: Colors.grey[600],
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: statusColor.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    tx.status.toUpperCase(),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: statusColor,
                      fontWeight: FontWeight.w600,
                      fontSize: 10,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  formattedDate,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: Colors.grey[500],
                  ),
                ),
              ],
            ),
          ],
        ),
        trailing: Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (tx.inrAmount > 0)
              Text(
                '₹${tx.inrAmount}',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                  color: theme.colorScheme.primary,
                ),
              ),
            if (tx.totalBtcSats > 0)
              Text(
                '${state.formatBTC(tx.totalBtcSats)} BTC',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: Colors.grey[600],
                ),
              ),
            if (tx.commissionInr > 0)
              Text(
                'Fee: ₹${tx.commissionInr}',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: Colors.grey[500],
                  fontSize: 10,
                ),
              ),
          ],
        ),
        onTap: () => _showTransactionDetails(context, tx, state, theme),
      ),
    );
  }

  Color _getStatusColor(String status) {
    switch (status.toUpperCase()) {
      case 'COMPLETED':
        return const Color(0xFF00C851);
      case 'PROCESSING':
        return const Color(0xFFFFBB33);
      case 'FAILED':
        return const Color(0xFFFF4444);
      case 'CANCELLED':
        return const Color(0xFF9E9E9E);
      default:
        return const Color(0xFF9E9E9E);
    }
  }

  String _formatDate(String isoString) {
    try {
      final date = DateTime.parse(isoString);
      final now = DateTime.now();
      final difference = now.difference(date);
      
      if (difference.inDays > 7) {
        return DateFormat('MMM dd, yyyy').format(date);
      } else if (difference.inDays > 0) {
        return '${difference.inDays}d ago';
      } else if (difference.inHours > 0) {
        return '${difference.inHours}h ago';
      } else if (difference.inMinutes > 0) {
        return '${difference.inMinutes}m ago';
      } else {
        return 'Just now';
      }
    } catch (e) {
      return 'Unknown';
    }
  }

  void _showTransactionDetails(BuildContext context, Tx tx, AppState state, ThemeData theme) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Transaction Details'),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildDetailRow('Type', tx.type == TxType.payVendor ? 'Payment to Vendor' : 'Bitcoin Cash Out'),
              _buildDetailRow('Status', tx.status.toUpperCase()),
              _buildDetailRow('Date', _formatDate(tx.createdAt)),
              if (tx.inrAmount > 0) _buildDetailRow('Amount (INR)', '₹${tx.inrAmount}'),
              if (tx.totalBtcSats > 0) _buildDetailRow('Amount (BTC)', '${state.formatBTC(tx.totalBtcSats)} BTC'),
              if (tx.commissionInr > 0) _buildDetailRow('Commission', '₹${tx.commissionInr}'),
              if (tx.vpa != null) _buildDetailRow('UPI ID', tx.vpa!),
              if (tx.vendorName != null) _buildDetailRow('Vendor', tx.vendorName!),
              if (tx.btcAddress != null) _buildDetailRow('BTC Address', tx.btcAddress!),
              _buildDetailRow('Rate', '₹${tx.rateInrPerBtc} per BTC'),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  Widget _buildDetailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 100,
            child: Text(
              '$label:',
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(color: Colors.grey),
            ),
          ),
        ],
      ),
    );
  }

  void _showFilterDialog(BuildContext context) {
    // TODO: Implement filter functionality
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Filter functionality coming soon!')),
    );
  }
}
