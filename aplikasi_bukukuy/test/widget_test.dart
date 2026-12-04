import 'package:aplikasi_bukukuy/models/book.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Book.fromJson menerima id & tahun berupa angka maupun string', () {
    final a = Book.fromJson({
      'id_buku': 7,
      'judul': 'Laskar Pelangi',
      'penulis': 'Andrea Hirata',
      'tahun_terbit': 2005,
    });
    expect(a.idBuku, '7');
    expect(a.tahunTerbit, '2005');

    final b = Book.fromJson({
      'id_buku': '8',
      'judul': 'Bumi',
      'penulis': 'Tere Liye',
      'tahun_terbit': '2014',
    });
    expect(b.idBuku, '8');
    expect(b.penerbit, isNull);
  });
}

  // Widget _buildList() {
  //   return RefreshIndicator(
  //     onRefresh: _refresh,
  //     child: ListView.builder(
  //       physics: const AlwaysScrollableScrollPhysics(),
  //       padding: const EdgeInsets.all(16),
  //       itemCount: _books.length,
  //       itemBuilder: (context, index) {
  //         final book = _books[index];
  //         return ListTile(
  //           leading: BookCover(
  //             coverUrl: book.coverUrl,
  //             width: 40,
  //             height: 56,
  //             borderRadius: 6,
  //           ),
  //           title: Text(book.judul),
  //           subtitle: Text(book.penulis),
  //           trailing: IconButton(
  //             icon: Icon(
  //               _isInShelf(book) ? Icons.bookmark : Icons.bookmark_border,
  //               color: _isInShelf(book) ? AppColors.orange : AppColors.grey,
  //             ),
  //             onPressed: () => _toggleShelf(book),
  //           ),
  //           onTap: () => _openDetail(book),
  //         );
  //       },
  //     ),
  //   );




// textAlign: TextAlign.center,
// textAlign: TextAlign.right,



// tambah halaman

// tamabah di login

// import './profile_screen.dart';



// import 'package:flutter/material.dart';

// import '../theme/app_colors.dart';

// class ProfileScreen extends StatelessWidget {
//   const ProfileScreen({super.key});

//   @override
//   Widget build(BuildContext context) {
//     return const Scaffold(
//       backgroundColor: AppColors.background,
//       body: SafeArea(
//         child: Column(),
//       ),
//     );
//   }
// }











































  //   Widget _buildList() {
  //   return RefreshIndicator(
  //     onRefresh: _refresh,
  //     child: ListView.separated(
  //       physics: const AlwaysScrollableScrollPhysics(),
  //       padding: const EdgeInsets.all(16),
  //       itemCount: _books.length,
  //       separatorBuilder: (context, index) => const SizedBox(height: 12),
  //       itemBuilder: (context, index) => _buildItem(_books[index]),
  //     ),
  //   );
  // }

  // Widget _buildItem(Book book) {
  //   return InkWell(
  //     onTap: () => _openDetail(book),
  //     borderRadius: BorderRadius.circular(12),
  //     child: Container(
  //       height: 104,
  //       padding: const EdgeInsets.all(10),
  //       decoration: BoxDecoration(
  //         color: AppColors.white,
  //         borderRadius: BorderRadius.circular(12),
  //         border: Border.all(color: AppColors.border),
  //       ),
  //       child: Row(
  //         children: [
  //           BookCover(
  //             coverUrl: book.coverUrl,
  //             width: 56,
  //             height: 82,
  //             borderRadius: 8,
  //           ),
  //           const SizedBox(width: 12),
  //           Expanded(
  //             child: Column(
  //               children: [
  //                 const Spacer(),
  //                 Row(
  //                   children: [
  //                     Expanded(
  //                       child: Text(
  //                         book.judul,
  //                         maxLines: 1,
  //                         overflow: TextOverflow.ellipsis,
  //                         style: const TextStyle(
  //                           fontSize: 14,
  //                           fontWeight: FontWeight.w600,
  //                           color: AppColors.navy,
  //                         ),
  //                       ),
  //                     ),
  //                   ],
  //                 ),
  //                 const SizedBox(height: 2),
  //                 Row(
  //                   children: [
  //                     Expanded(
  //                       child: Text(
  //                         book.penulis,
  //                         maxLines: 1,
  //                         overflow: TextOverflow.ellipsis,
  //                         style: const TextStyle(
  //                           fontSize: 12,
  //                           color: AppColors.grey,
  //                         ),
  //                       ),
  //                     ),
  //                   ],
  //                 ),
  //                 const Spacer(),
  //               ],
  //             ),
  //           ),
  //           IconButton(
  //             tooltip: _isInShelf(book) ? 'Hapus dari rak' : 'Simpan ke rak',
  //             icon: Icon(
  //               _isInShelf(book) ? Icons.bookmark : Icons.bookmark_border,
  //               color: _isInShelf(book) ? AppColors.orange : AppColors.grey,
  //             ),
  //             onPressed: () => _toggleShelf(book),
  //           ),
  //         ],
  //       ),
  //     ),
  //   );