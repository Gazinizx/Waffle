import 'package:material_ui/material_ui.dart';
import '../../core/backend.dart';
class BusinessReviewsPage extends StatefulWidget {
 const BusinessReviewsPage({required this.businessId,super.key}); final String businessId;
 @override State<BusinessReviewsPage> createState()=>_BusinessReviewsPageState();
}
class _BusinessReviewsPageState extends State<BusinessReviewsPage>{
 late Future<List<Map<String,dynamic>>> future;
 @override void initState(){super.initState();future=load();}
 Future<List<Map<String,dynamic>>> load()async{final rows=await Backend.client.from('business_reviews').select('id,rating,comment,created_at,orders(order_number,customer_name_snapshot)').eq('business_id',widget.businessId).order('created_at',ascending:false).limit(100);return rows.map((r)=>Map<String,dynamic>.from(r)).toList();}
 @override Widget build(BuildContext context)=>Theme(data:Theme.of(context).copyWith(brightness:Brightness.dark,colorScheme:ColorScheme.fromSeed(seedColor:const Color(0xFFFFA51F),brightness:Brightness.dark),scaffoldBackgroundColor:const Color(0xFF101014),appBarTheme:const AppBarTheme(backgroundColor:Color(0xFF101014),foregroundColor:Color(0xFFFFF4E7)),cardTheme:CardThemeData(color:const Color(0xFF1D1D24),elevation:0,margin:EdgeInsets.zero,shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(18),side:const BorderSide(color:Color(0xFF303039)))),child:Scaffold(appBar:AppBar(title:const Text('Değerlendirmeler')),body:FutureBuilder<List<Map<String,dynamic>>>(future:future,builder:(context,s){
  if(s.connectionState==ConnectionState.waiting)return const Center(child:CircularProgressIndicator());
  if(s.hasError)return Center(child:TextButton(onPressed:()=>setState(()=>future=load()),child:const Text('Yeniden dene')));
  final rows=s.data??const <Map<String,dynamic>>[];final avg=rows.isEmpty?0.0:rows.fold<int>(0,(v,r)=>v+(r['rating'] as int))/rows.length;final counts=List<int>.generate(5,(i)=>rows.where((r)=>r['rating']==i+1).length);
  return RefreshIndicator(onRefresh:()async{setState(()=>future=load());await future;},child:ListView(padding:const EdgeInsets.all(18),children:[
   Card(child:Padding(padding:const EdgeInsets.all(20),child:Column(children:[
    Text(avg.toStringAsFixed(1),style:const TextStyle(fontSize:42,fontWeight:FontWeight.w900)),
    Row(mainAxisAlignment:MainAxisAlignment.center,children:List.generate(5,(i)=>Icon(i<avg.round()?Icons.star_rounded:Icons.star_outline_rounded,color:const Color(0xFFD58A3A),size:25))),
    Text('${rows.length} değerlendirme'),const SizedBox(height:14),
    ...List.generate(5,(i){final n=5-i,c=counts[4-i];return Padding(padding:const EdgeInsets.symmetric(vertical:4),child:Row(children:[SizedBox(width:48,child:Text('$n yıldız')),Expanded(child:LinearProgressIndicator(value:rows.isEmpty?0:c/rows.length,minHeight:8,color:const Color(0xFFD58A3A))),SizedBox(width:30,child:Text('$c'))]));})
   ]))),
   const SizedBox(height:18),const Text('Müşteri yorumları',style:TextStyle(fontSize:18,fontWeight:FontWeight.w900)),
   if(rows.isEmpty)const Card(child:Padding(padding:EdgeInsets.all(22),child:Text('Henüz değerlendirme yok. Tamamlanan siparişlerden sonra müşteriler puan verebilir.')))
   else ...rows.map((r){final o=r['orders'] is Map?Map<String,dynamic>.from(r['orders'] as Map):<String,dynamic>{};final dt=DateTime.tryParse(r['created_at'] as String)?.toLocal();final date=dt==null?'':'${dt.day.toString().padLeft(2,'0')}.${dt.month.toString().padLeft(2,'0')}.${dt.year}';return Card(margin:const EdgeInsets.only(bottom:9),child:Padding(padding:const EdgeInsets.all(14),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
    Row(children:[Expanded(child:Text(o['customer_name_snapshot'] as String? ?? 'Müşteri',style:const TextStyle(fontWeight:FontWeight.w800))),Text(date,style:const TextStyle(fontSize:11))]),
    Row(children:List.generate(5,(i)=>Icon(i<(r['rating'] as int)?Icons.star_rounded:Icons.star_outline_rounded,color:const Color(0xFFD58A3A),size:18))),
    if((r['comment'] as String? ?? '').isNotEmpty)Text(r['comment'] as String),
    Text('Sipariş #${o['order_number']??'—'}',style:const TextStyle(fontSize:11))
   ])));})
  ]));
 }));
}
