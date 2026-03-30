import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:kamai/theme/kawai_theme.dart';
import 'dart:async';

// ─── Philippine Geographic Data (Region → City/Municipality → Barangays) ──────

const Map<String, Map<String, List<String>>> _phGeoData = {
  'NCR': {
    'Manila': ['Binondo','Ermita','Intramuros','Malate','Paco','Pandacan','Port Area','Quiapo','Sampaloc','San Andres','San Miguel','San Nicolas','Santa Ana','Santa Cruz','Santa Mesa','Tondo'],
    'Quezon City': ['Bagong Silangan','Batasan Hills','Commonwealth','Cubao','Diliman','Fairview','Holy Spirit','Kamuning','Loyola Heights','Matandang Balara','Novaliches','Project 4','Project 6','Project 7','Project 8','Quezon Avenue','San Bartolome','San Francisco del Monte','Teachers Village','UP Campus','West Triangle'],
    'Makati': ['Bel-Air','Cembo','Comembo','East Rembo','Forbes Park','Guadalupe Nuevo','Guadalupe Viejo','Kasilawan','La Paz','Legazpi Village','Magallanes','Olympia','Palanan','Pinagkaisahan','Pio del Pilar','Poblacion','Rockwell','San Antonio','San Lorenzo','Singkamas','South Cembo','Tejeros','Urdaneta','Valenzuela','West Rembo'],
    'Pasig': ['Bagong Ilog','Bagong Katipunan','Bambang','Buting','Caniogan','Dela Paz','Kalawaan','Kapasigan','Kapitolyo','Malinao','Manggahan','Maybunga','Oranbo','Ortigas','Palatiw','Pinagbuhatan','Pineda','Rosario','Sagad','San Antonio','San Joaquin','San Jose','San Nicolas','Santa Lucia','Santolan','Sumilang','Ugong'],
    'Taguig': ['Bagumbayan','Bambang','Calzada','Central Bicutan','Central Signal Village','Fort Bonifacio','Hagonoy','Ibayo-Tipas','Katuparan','Ligid-Tipas','Lower Bicutan','Maharlika Village','Napindan','New Lower Bicutan','North Daang Hari','North Signal Village','Palingon','Pinagsama','San Miguel','Santa Ana','South Daang Hari','South Signal Village','Tuktukan','Upper Bicutan','Ususan','Wawa','Western Bicutan'],
    'Mandaluyong': ['Addition Hills','Bagong Silang','Barangka Drive','Barangka Ibaba','Barangka Ilaya','Barangka Itaas','Buayang Bato','Burol','Daang Bakal','Hagdan Bato Itaas','Hagdan Bato Libis','Harapin ang Bukas','Highway Hills','Hulo','Mabini-J. Rizal','Malamig','Mauway','Namayan','New Zañiga','Old Zañiga','Pag-asa','Plainview','Pleasant Hills','Poblacion','San Joaquin','Vergara','Wack-Wack Greenhills'],
    'Parañaque': ['Baclaran','BF Homes','Don Bosco','Don Galo','El Huzon','La Huerta','Merville','Moonwalk','San Antonio','San Dionisio','San Isidro','San Martin de Porres','Santo Niño','Sun Valley','Tambo','Vitalez'],
    'Las Piñas': ['Almanza Dos','Almanza Uno','B.F. International Village','CAA/BF International','Daniel Fajardo','Elias Aldana','Ilaya','Manuyo Dos','Manuyo Uno','Pamplona Dos','Pamplona Tres','Pamplona Uno','Pilar','Pulang Lupa Dos','Pulang Lupa Uno','Talon Dos','Talon Kuatro','Talon Singko','Talon Tres','Talon Uno','Zapote'],
    'Caloocan': ['Bagong Barrio','Bagumbong','Barangay 1','Barangay 14','Barangay 21','Barangay 50','Barangay 56','Camarin','Deparo','Grace Park','Kaunlaran','Llano','Maypajo','Monumento','Parang','Sangandaan','Tala','Bagbaguin','Malaria'],
    'Marikina': ['Barangka','Calumpang','Concepcion Dos','Concepcion Uno','Fortune','Industrial Valley','Jesus dela Peña','Malanday','Nangka','Parang','San Roque','Santa Elena','Santo Niño','Tañong','Tumana'],
    'Muntinlupa': ['Alabang','Ayala Alabang','Bayanan','Buli','Cupang','New Alabang','Poblacion','Putatan','Sucat','Tunasan'],
    'Valenzuela': ['Arkong Bato','Bagbaguin','Balangkas','Bignay','Bisig','Canumay East','Canumay West','Coloong','Dalandanan','Gen. T. de Leon','Isla','Karuhatan','Lawang Bato','Lingunan','Mabolo','Malanday','Malinta','Mapulang Lupa','Marulas','Maysan','Palasan','Parada','Pasolo','Poblacion','Polo','Punturin','Rincon','Tagalag','Ugong','Viente Reales','Wawang Pulo'],
    'Malabon': ['Acacia','Baritan','Bayan-Bayanan','Catmon','Concepcion','Dampalit','Flores','Hulong Duhat','Ibaba','Longos','Maysilo','Muzon','Niugan','Panghulo','Potrero','San Agustin','Santolan','Tañong','Tinajeros','Tonsuya','Tugatog'],
    'Navotas': ['Bagumbayan North','Bagumbayan South','Bangculasi','Daanghari','Navotas East','Navotas West','North Bay Boulevard North','North Bay Boulevard South','San Jose','San Rafael Village','San Roque','Sipac-Almacen','Tangos North','Tangos South'],
    'Pateros': ['Aguho','Magtanggol','Martinville','Poblacion','San Pedro','San Pedro Sto. Niño','Tabacalera'],
    'San Juan': ['Addition Hills','Balong-Bato','Batis','Corazon de Jesus','Ermitaño','Greenhills','Isabelita','Kabayanan','Little Baguio','Maytunas','Onse','Pasadeña','Pedro Cruz','Progreso','Rivera','Salapan','San Perfecto','Santa Lucia','Tibagan','West Crame'],
  },
  'CAR': {
    'Baguio City': ['Abanao-Zandueta','Alfonso Tabora','Ambiong','Andres Bonifacio','Asin Road','Aurora Hill','Bagong Lipunan','Bakakeng Central','Bakakeng North','Balsigan','Bayan Park','BGH Compound','Cabinet Hill','Camp 7','Camp 8','Camp Allen','Campo Filipino','City Camp Central','Dominican Hill','Dontogan','Engineers Hill','Fairview','Happy Hollow','Harrison Road','Irisan','Kayang-Hilltop','Loakan Proper','Lower Rock Quarry','Lualhati','Outlook Drive','Pacdal','Padre Burgos','Pinsao Proper','Quirino Hill','Rock Quarry','Saint Joseph Village','Session Road','South Drive','Trancoville','Upper Rock Quarry'],
    'Tabuk City': ['Bulanao Norte','Bulanao Sur','Dagupan Centro','Dagupan East','Dagupan West','Gobgob','Magnao','Mabaca','Nambaran','Naneng','Tuga'],
    'Bangued': ['Bangued Proper','Lujong','Naguilian','Pidigan','San Juan','Tayum'],
    'La Trinidad': ['Balili','Beckel','Betag','Bineng','Cruz','Puguis','Shilan','Tawang','Wangal'],
    'Lagawe': ['Lagawe Proper','Baguinge','Burnay','Caba','Cawayan','Ibulao','Naagas','Potia','Tungngod'],
    'Bontoc': ['Bontoc Proper','Alab Oriente','Alab Proper','Balili','Bayyo','Dalican','Gonogon','Guina-ang','Mainit','Maligcong','Samoki','Talubin','Tukucan'],
    'Kabugao': ['Kabugao Proper','Bulu','Calafug','Cagaluan','Cudal','Kubao','Mabaca','Nabuangan','Talao','Tuygan'],
    'Tinoc': ['Tinoc Proper','Ahin','Ba-ug','Banao','Banguinan','Dao-angan','Gumhang','Poblacion','Takdug'],
  },
  'Region I': {
    'Laoag City': ['Barangay 1','Barangay 2','Barangay 3','Barangay 4','Barangay 5','Barangay 6','Barangay 7','Barangay 8','Barangay 9','Barangay 10','Barangay 11','Barangay 12','Barangay 13','Barangay 14','Barangay 15','Barangay 16','Barangay 17','Barangay 18','Barangay 19','Barangay 20','Barangay 21','Barangay 22','Barangay 23','Barangay 24','Barangay 25','Barangay 26','Barangay 27','Barangay 28','Barangay 29','Barangay 30','Barangay 31','Barangay 32','Barangay 33','Barangay 34','Barangay 35','Barangay 36','Barangay 37','Barangay 38','Barangay 39','Barangay 40'],
    'San Fernando City': ['Abut','Apaleng','Bacsil','Bangcusay','Barangay I','Barangay II','Barangay III','Barangay IV','Biday','Birunget','Bungro','Cabaroan','Calunetan','Camangaan','Canaoay','Carlatan','Catbangen','Dallangayan Este','Dallangayan Oeste','Dalumpinas Este','Dalumpinas Oeste','Ilocanos Norte','Ilocanos Sur','Langcuas','Lingsat','Madayegdeg','Mabini','Nagyubuyuban','Namtutan','Narra Este','Narra Oeste','Pagdalagan Norte','Pagdalagan Sur','Parian Este','Parian Oeste','Pias','Poro','Puspus','Sacyud','Sagayad','San Juan','San Vicente','Santiago Norte','Santiago Sur','Saoay','Sevilla','Siboan-Otong','Tanqui','Tanquigan'],
    'Dagupan City': ['Bacayao Norte','Bacayao Sur','Barangay I','Barangay II','Barangay III','Bolosan','Bonuan Binloc','Bonuan Boquig','Bonuan Gueset','Calmay','Carael','Caranglaan','Herrero','Lasip Chico','Lasip Grande','Lomboy','Lucao','Malued','Mamalingling','Mangin','Mayombo','Pantal','Poblacion Oeste','Pogo Chico','Pogo Grande','Pugaro Suit','Salapingao','Salisay','Tambac','Tapuac','Tebeng'],
    'Vigan City': ['Ayusan Norte','Ayusan Sur','Barangay I','Barangay II','Barangay III','Barangay IV','Barangay V','Barangay VI','Barangay VII','Barangay VIII','Barangay IX','Barangay X','Camangaan','Mindoro','Nagsangalan','Pantay Daya','Pantay Fatima','Pantay Laud','Paoa','Raois','Rugsuanan','Salindeg','San Jose','San Julian Norte','San Julian Sur','San Pedro','Tamag'],
    'Batac City': ['Ablan','Baay','Baligat','Barat','Bungon','Busiing Norte','Busiing Sur','Cagayan','Capacuan','Carramoran','Casambalangan','Catugay','Davila','Dodan','Gaang','Gil Apostol','Laguerta','Lanas','Latab','Lerao','Linnapacan Norte','Linnapacan Sur','Mabaleng','Magnuang','Masadag','Nagbacalan','Palongpong','Parang','Pasngal','Payac','Pias Norte','Pias Sur','Poblacion East','Poblacion West','Quiling Norte','Quiling Sur','Quiom','Sabuanan','San Julian','San Marcos','Sangladan Norte','Sangladan Sur','Santa Rosa','Sapat','Sulbec','Tabucolan'],
    'Candon City': ['Allangigan Primero','Allangigan Segundo','Ayusan','Balingcanaway','Barudada','Cabaroan Daya','Cabaroan Laud','Calaoaan','Calongbuyan','Caterman','Cubcubboot','Darapidap','Gabriela Silang','Lanipao','Loaong Abaoay','Loaong San Antonio','Maasin','Magsaysay','Napadaan','Panipican','Paratong','Parioc Primero','Parioc Segundo','Patpata Primero','Patpata Segundo','Paypayad','Poblacion Norte','Poblacion Sur','San Isidro','San Jose','San Juan','San Nicolas','San Pedro','Santa Lucia','Sarmingan','Suagayan','Tablac'],
    'Alaminos City': ['Alos','Amandiego','Amangbangan','Balangobong','Balaoc','Baniket','Bawbawang','Binalay','Boboy','Bocboc East','Bocboc West','Bued','Cabatuan','Cayucay','Dulacre','Duplac','Galang','Gewang','Guiguilonen','Guilig','Inerangan','Landas','Luan','Lucap','Maawi','Macalva Norte','Macalva Sur','Magsaysay','Mona','Palamis','Pangapisan Norte','Pangapisan Sur','Poblacion','Pocal-pocal','Pogo','Quibuar','Sabangan','San Antonio','San Jose','San Roque','San Vicente','Santa Maria','Santa Rosa','Tanaytay','Tangcarang','Tawintawin','Telbang','Victoria'],
  },
  'Region II': {
    'Tuguegarao City': ['Annafunan East','Annafunan West','Atulayan Norte','Atulayan Sur','Bagay','Buntun','Caggay','Capatan','Carig Norte','Carig Sur','Caritan Centro','Caritan Norte','Caritan Sur','Cataggaman Nuevo','Cataggaman Pardo','Cataggaman Viejo','Centro 1','Centro 2','Centro 3','Centro 4','Centro 5','Centro 6','Centro 7','Centro 8','Centro 9','Centro 10','Centro 11','Centro 12','Dadda','Gosi Norte','Gosi Sur','Larion Alto','Larion Bajo','Leonarda','Libag Norte','Libag Sur','Linao East','Linao Norte','Linao West','Nambbalan Norte','Nambbalan Sur','Pallua Norte','Pallua Sur','Pengue-Ruyu','Reyes','San Gabriel','Tagga','Tanza','Ugac Norte','Ugac Sur'],
    'Ilagan City': ['Alibagu','Allinguigan 1st','Allinguigan 2nd','Allinguigan 3rd','Alulu','Ammugauan','Camalobalo','Camu','Centro 1','Centro 2','Centro 3','Dalibubon','Daligan','Disiit','Fugu','Gayong-Gayong Norte','Gayong-Gayong Sur','Guinatan','Ibujos','Iconog','Imurong','Jang','Jurisdiction','Linamanan','Lucbuban','Malasin','Manaring','Minallo','Morado','Naguilian','Nanengetan','Naruang','Nilumisu','Pattao','Quinagabian','Rang-ayan','Rugao','Salinungan Proper','San Felipe','San Isidro','San Juan','San Luis','San Pablo','San Pedro','Sandiat Centro','Sandiat East','Sandiat West','Santa Victoria','Santo Tomas','Sinippil','Sisim','Tangcag','Turod'],
    'Santiago City': ['Abar 1st','Abar 2nd','Ambatali','Balintocatoc','Baluarte','Baquiran','Bascaran','Burgos','Cabaruan','Cabulay','Calaoagan Bassit','Calaoagan Dackel','Callao','Catabban','Cauayan','Divisoria','Dubinan East','Dubinan West','Luna','Mabini','Malvar','Malalam','Maligaya','Manaoag','Mararigue','Naggasican','Naguilian','Panorama','Pinoma','Poblacion','Sagana','San Andres','San Guillermo','San Jose','Santiago East','Santiago West','Sinili','Sinsayon','Sur Bassit','Sur Dackel','Tominanga'],
    'Cauayan City': ['Alinguigan','Anagguan','Angadanan','Aurora','Bugatay','Burgos','Calamagui East','Calamagui West','Calaoagan','District 1','District 2','District 3','Duminit','Faustino','Gagabutan','Gamu','Labinab','Linglingay','Luna Norte','Luna Sur','Mabuhay','Maligaya','Manaoag','Naguilian','Nilumisu','Nungnungan 1','Nungnungan 2','Pinggianaan','Ramos East','Ramos West','San Antonio','San Fermin','San Luis','Sicalao','Simimbaan','Sinamar','Villa Concepcion','Villa Luna','Villa Paz','Villa Pereda','Villa Pimping'],
    'Solano': ['Barancuernos','Bonifacio','Calaoagan','Centro','Imelda','Impig','Lablabo','Lactawan','Osmeña','Poblacion I','Poblacion II','Poblacion III','Rosario','Roxas','Salvacion','San Juan','San Roque','Santo Tomas','Villa Coloma','Villa Luna'],
    'Bayombong': ['Barraca','Buag','Bulala Norte','Bulo','Calaoagan','Casat','Osmeña','Paitan East','Paitan West','Papaya','Pattao','Ramos','Salvacion','San Nicolas','Soledad East','Soledad West','Tuding'],
  },
  'Region III': {
    'Angeles City': ['Agapito Del Rosario','Amsic','Anunas','Balibago','Capaya','Claro M. Recto','Cuayan','Cutcut','Cutud','Lourdes Norte','Lourdes Sur','Lourdes Sur East','Malabanias','Margot','Mining','Pampang','Pandan','Pulung Bulu','Pulung Cacutud','Pulung Maragul','Salapungan','San Jose','San Nicolas','Santa Teresita','Santa Trinidad','Santo Cristo','Santo Domingo','Santo Rosario','Sapalibutad','Sapangbato','Tabun','Virgen Delos Remedios'],
    'San Fernando City': ['Alasas','Baliti','Bulaon','Calulut','Del Carmen','Del Pilar','Del Rosario','Dela Paz Norte','Dela Paz Sur','Dolores','Juliana','Lara','Lourdes','Magliman','Maimpis','Malino','Malpitic','Pandaras','Panipuan','Pulung Bulu','Quebiawan','Saguin','San Agustin','San Felipe','San Isidro','San Jose','San Juan','San Nicolas','San Pedro','Santa Lucia','Santa Restituta','Santo Niño','Santo Rosario','Sindalan','Telabastagan'],
    'Olongapo City': ['Bajac-Bajac','Banicain','Barreto','East Bajac-Bajac','Gordon Heights','Kalaklan','Mabayuan','New Cabalan','New Ilalim','New Kababae','New Kalalake','Old Cabalan','Pag-asa','Santa Rita','West Tapinac'],
    'Meycauayan City': ['Bagbaguin','Bahay Pare','Bancal','Banga','Bayugo','Caingin','Calvario','Camalig','Gasak','Hulo','Iba','Langka','Lawa','Libtong','Liputan','Longos','Malhacan','Pajo','Pandayan','Pantoc','Perez','Poblacion','Saluysoy','Tugatog','Ubihan','Zamora'],
    'Malolos City': ['Anilao','Atlag','Babatnin','Bagna','Bagong Bayan','Balayong','Balite','Bangkal','Banuyo','Barasoain','Barihan','Bulihan','Bungahan','Caingin','Calero','Caliligawan','Canalate','Caniogan','Catmon','Centro I','Centro II','Cofradia','Dakila','Guinhawa','Ligas','Liyang','Longos','Look 1st','Look 2nd','Lugam','Mabolo','Mambog','Masile','Matimbo','Mojon','Namayan','Niugan','Pamarawan','Panasahan','Pinagbakahan','San Agustin','San Gabriel','San Juan','San Pablo','San Vicente','Santa Cruz','Santa Ines','Santiago','Santo Rosario','Santol','Sumapang Bata','Sumapang Matanda','Taal','Tikay'],
    'Cabanatuan City': ['Aduas Centro','Aduas Norte','Aduas Sur','Bagong Buhay','Bagong Sikat','Bakod Bayan','Balite','Bantug Norte','Bantug Sur','Barlis','Barrera District','Bernardo District','Bitas','Bonifacio District','Bravo','Buenavista','Bulaon Resettlement','Buliran','Buliran II','Caalibangbangan','Cabu','Campo Tinio','Caritan Sur','Catalanacan','Cavite','Cuyapo','Daan Sarile','Dicarma','Dimasalang','Dionisio S. Garcia','Disierto','Don Tomas Joson','E. Vergara','Hermogenes C. Concepcion','Ibabao-Bitas','Imelda District','Isla','Kalikid Norte','Kalikid Sur','Kapitan Pepe','Lagare','Lim Cacho','Magsaysay South','Mapalad','Matadero','Meiling','Obrero','Padre Crisostomo','Pagas','Palagay','Pantoc','Plaridel','Poblacion 1','Poblacion 2','Poblacion 3','Pula','Quezon District','Rizdelan','San Isidro','San Josef Norte','San Josef Sur','San Juan Accfa','San Rafael','Santa Arcadia','Sanbermicristi','Sinipit Bubon','Sicsican Matanda','Tigib'],
    'Balanga City': ['Bagong Silang','Camacho','Cupang','Dangcol','Ibayo','Leyes','Malabia','Munting Batangas','Palihan','Poblacion','Puerto Rivas Ibaba','Puerto Rivas Itaas','Reserva','Sibacan','Talisay','Tanato','Tenejero','Tortugas','Tuyo'],
    'Tarlac City': ['Aguso','Alvindia Segundo','Amucao','Armenia','Asturais','Atioc','Balingcanaway','Banaba','Bantog','Baras-Baras','Batang-Batang','Binauganan','Bora','Buenavista','Buhilit','Burot','Calingcuan','Capehan','Carangian','Care','Central','Culipat','Cut-Cut I','Cut-Cut II','Dalayap','Dela Paz','Dolores','Don Mariano Marcos','Encarnacion','Iba','Ligtasan','Lourdes','Mabini','Magaspac','Malacampa','Maliwalo','Mapalacsiao','Marawi','Matatalaib','Moriones','Motrico','Munang','Nagserialan','Pag-asa','Pamaldan','Paniqui','Paraiso','Poblacion','Salapungan','San Carlos','San Francisco','San Isidro','San Jose','San Juan de Mata','San Luis','San Manuel','San Miguel','San Rafael','San Sebastian','San Vicente','Santa Cruz','Santa Lucia','Santa Maria','Santa Rosa','Santo Cristo','Santo Domingo','Sapang Maragul','Sapang Tagalog','Sepung Bulaon','Sinait','Suaverdez','Tibag','Tibagan','Trinidad'],
  },
  'Region IV-A': {
    'Calamba City': ['Bagong Kalsada','Banadero','Banlic','Batino','Burol','Camaligan','Canlubang','Halang','Hornalan','Kay-Anlog','La Mesa','Laguerta','Lawa','Lecheria','Lingga','Looc','Maunong','Mayapa','Milagrosa','Paciano Rizal','Palingon','Palo-Alto','Pansol','Parian','Prinza','Punta','Putol','Real','Saimsim','Sampiruhan','San Cristobal','San Jose','San Juan','Soledad','Sucol','Turbina','Ulango','Uwisan'],
    'Santa Rosa City': ['Aplaya','Balibago','Caingin','Dila','Dita','Don Jose','Ibaba','Kanluran','Labas','Macabling','Malitlit','Malusak','Market Area','Pooc','Pulong Santa Cruz','Sinalhan','Tagapo'],
    'Antipolo City': ['Bagong Nayon','Beverly Hills','Calawis','Cupang','Dalig','Dela Paz','Inarawan','Mambugan','Mayamot','Muntingdilaw','San Isidro','San Jose','San Juan','San Luis','San Roque','Santa Cruz','Santo Niño'],
    'Lucena City': ['Barangay 1','Barangay 2','Barangay 3','Barangay 4','Barangay 5','Barangay 6','Barangay 7','Barangay 8','Barangay 9','Barangay 10','Barra','Bocohan','Cotta','Dalahican','Domoit','Gulang-Gulang','Ibabang Dupay','Ibabang Iyam','Ibabang Talim','Ilayang Dupay','Ilayang Iyam','Ilayang Talim','Isabang','Market View','Mayao Castillo','Mayao Crossing','Mayao Kanluran','Mayao Parada','Ransohan','Salinas','Talao-Talao'],
    'Bacoor City': ['Bacoor I','Bacoor II','Bacoor III','Bacoor IV','Bacoor V','BF Homes','Bayanan','Campo Santo','Digman','Dulong Bayan','Habay I','Habay II','Kaingin','Ligas I','Ligas II','Ligas III','Mabolo I','Mabolo II','Mabolo III','Mambog I','Mambog II','Mambog III','Mambog IV','Mambog V','Mangingisda','Niog I','Niog II','Niog III','P.F. Espiritu I','P.F. Espiritu II','P.F. Espiritu III','P.F. Espiritu IV','P.F. Espiritu V','P.F. Espiritu VI','P.F. Espiritu VII','Panapaan I','Panapaan II','Panapaan III','Panapaan IV','Panapaan V','Panapaan VI','Panapaan VII','Panapaan VIII','Queens Row Central','Queens Row East','Queens Row West','Real I','Real II','Salinas I','Salinas II','Salinas III','Salinas IV','San Nicolas I','San Nicolas II','San Nicolas III','Sineguelasan','Talaba I','Talaba II','Talaba III','Talaba IV','Talaba V','Talaba VI','Talaba VII','Zapote I','Zapote II','Zapote III','Zapote IV','Zapote V'],
    'Dasmariñas City': ['Burol I','Burol II','Burol Main','Emmanuel Bergado I','Emmanuel Bergado II','Francisco I','Francisco II','Habay I','Habay II','Langkaan I','Langkaan II','Luzviminda I','Luzviminda II','Paliparan I','Paliparan II','Paliparan III','Sampaloc I','Sampaloc II','Sampaloc III','Sampaloc IV','Sampaloc V','San Agustin I','San Agustin II','San Agustin III','San Andres I','San Andres II','San Andres III','San Antonio de Padua I','San Antonio de Padua II','San Dionisio I','San Dionisio II','San Esteban I','San Esteban II','San Isidro Labrador I','San Isidro Labrador II','San Jose','San Lorenzo Ruiz I','San Lorenzo Ruiz II','San Luis I','San Luis II','San Manuel I','San Manuel II','San Mateo I','San Mateo II','San Miguel I','San Miguel II','San Simon I','San Simon II','Santa Cristina I','Santa Cristina II','Santa Cruz I','Santa Cruz II','Santa Cruz III','Santa Cruz IV','Santa Cruz V','Santa Fe I','Santa Fe II','Santa Felomina I','Santa Felomina II','Santa Lucia I','Santa Lucia II','Santa Maria I','Santa Maria II','Santo Cristo I','Santo Cristo II','Santo Niño I','Santo Niño II','Zone I Poblacion','Zone II Poblacion','Zone III Poblacion','Zone IV Poblacion'],
    'Imus City': ['Alapan I-A','Alapan I-B','Alapan I-C','Alapan II-A','Alapan II-B','Anabu I-A','Anabu I-B','Anabu I-C','Anabu I-D','Anabu I-E','Anabu I-F','Anabu I-G','Anabu II-A','Anabu II-B','Anabu II-C','Anabu II-D','Anabu II-E','Anabu II-F','Bayan Luma I','Bayan Luma II','Bayan Luma III','Bayan Luma IV','Bayan Luma V','Bayan Luma VI','Bayan Luma VII','Bayan Luma VIII','Bayan Luma IX','Bucandala I','Bucandala II','Bucandala III','Bucandala IV','Bucandala V','Carsadang Bago I','Carsadang Bago II','Magdalo','Maharlika','Malagasang I-A','Malagasang I-B','Malagasang I-C','Malagasang I-D','Malagasang I-E','Malagasang I-F','Malagasang I-G','Malagasang II-A','Malagasang II-B','Malagasang II-C','Malagasang II-D','Malagasang II-E','Malagasang II-F','Malagasang II-G','Mariano Espeleta I','Mariano Espeleta II','Mariano Espeleta III','Palico I','Palico II','Palico III','Palico IV','Pasong Buaya I','Pasong Buaya II','Poblacion I-A','Poblacion I-B','Poblacion I-C','Poblacion II-A','Poblacion II-B','Poblacion III-A','Poblacion III-B','Poblacion IV-A','Poblacion IV-B','Tanzang Luma I','Tanzang Luma II','Tanzang Luma III','Tanzang Luma IV','Tanzang Luma V','Tanzang Luma VI','Toclong I-A','Toclong I-B','Toclong I-C','Toclong II-A','Toclong II-B'],
    'Lipa City': ['Anilao','Anilao-Labac','Antipolo del Norte','Antipolo del Sur','Bagong Pook','Balintawak','Banaybanay','Banlic','Banyaga','Barangay 1 (Poblacion)','Barangay 2 (Poblacion)','Barangay 3 (Poblacion)','Barangay 4 (Poblacion)','Barangay 5 (Poblacion)','Barangay 6 (Poblacion)','Barangay 7 (Poblacion)','Barangay 8 (Poblacion)','Barangay 9 (Poblacion)','Barangay 10 (Poblacion)','Barangay 11 (Poblacion)','Barangay 12 (Poblacion)','Barangay 13 (Poblacion)','Barangay 14 (Poblacion)','Barangay 15 (Poblacion)','Barangay 16 (Poblacion)','Barangay 17 (Poblacion)','Barangay 18 (Poblacion)','Barangay 19 (Poblacion)','Barangay 20 (Poblacion)','Balete','Bolbok','Bono-Bono','Buan','Bulacnin','Bulaklak','Calamias','Cumba','Dagatan','Duhatan','Halang','Inosluban','Kayumanggi','Latag','Lodlod','Lumbang','Mabini','Malagonlong','Malitlit','Marawoy','Mataas na Lupa','Munting Pulo','Pagolingin Bata','Pagolingin East','Pagolingin West','Pangao','Pinagkawitan','Pinagtongulan','Plaridel','Poblacion Barangay 1-20','Quezon','Rizal','Sabang','Sampaguita','San Benito','San Carlos','San Celestino','San Francisco','San Guillermo','San Jose','San Lucas','San Salvador','San Sebastian','Santiago','Santol','Sico','Talisay','Tambo','Tangob','Tanguay','Tibig','Tipacan'],
  },
  'Region IV-B': {
    'Calapan City': ['Balingayan','Balite','Baruyan','Batino','Bayanan I','Bayanan II','Biga','Bondoc','Bucayao','Buhuan','Bulusan','Calero','Camansihan','Caniogan I','Caniogan II','Comunal','Guinobatan','Gulod','Gutad','Ibaba East','Ibaba West','Ilaya','Laguna','Lazareto','Libis','Lumangbayan','Mahal Na Pangalan','Maharlika','Malad','Malamig','Managpi','Maruclap','Poblacion I','Poblacion II','Poblacion III','Poblacion IV','San Antonio','San Vicente Central','San Vicente East','San Vicente North','San Vicente West','Sapul','Silonay','Suqui','Tawagan','Tibag','Tukuran','Tumana','Wawa'],
    'Puerto Princesa City': ['Bacungan','Bagong Bayan','Bagong Silang','Bancao-Bancao','Binduyan','Buenavista','Cabayugan','Concepcion','Inagawan','Irawan','Iwahig','Kalibo','Kamuning','Langogan','Macarascas','Magara','Maguntianes','Manalo','Mangingisda','Marufinas','Maruyog','Masipag','Matiyaga','Maunlad','Milpitas','Model','Montible','Napsan','New Panggangan','Pagkakaisa','San Jose','San Manuel','San Miguel','San Pedro','San Rafael','Santa Cruz','Santa Lourdes','Santa Lucia','Santa Monica','Simpocan','Tagburos','Tagumpay','Tanabag','Tanglaw','Tiniguiban'],
    'San Jose': ['Ambulong','Bangkatan','Bayotbot','Bubog','Caminawit','Ipil','Labasan','Lapnas','Linak','Mangarin','Murtha','Natandol','Pag-asa','Poblacion I','Poblacion II','Poblacion III','San Agustin Norte','San Agustin Sur','San Roque','Tarusan','Tibag','Udalo','Wawa'],
    'Roxas': ['Ambulong','Bagumbayan','Bagunbayan','Buenavista','Danlig','Dumarao','Ilaya','Libertad','Libtong','Liwanag','Lumangbayan','Malawaan','Maluanluan','Maremegmeg','Mase','Morocborocan','Paadjao','Pag-asa','Paglalayag','Pinagsabitan','Poblacion I','Poblacion II','Poblacion III','Tagumpay','Villareal'],
  },
  'Region V': {
    'Legazpi City': ['Arimbay','Bagong Abre','Bagumbayan','Banquerohan','Bigaa','Bonga','Bonot','Buragwis','Buso','Buyuan','Cabagaan','Capantolan','Cruzada','Dap-dap','Del Rosario','Estanza','Gogon','Homapon','Imalnod','Lapu-lapu','Limpondo','Linao','Magallanes','Maoyod','Maysua','Naga','Pawa','Pinaric','Rawis','Sagpon','Sagrada','Salvacion','San Joaquin','San Roque','Sanquiangan','Tagas','Tigman','Tiwi','Victory Village'],
    'Naga City': ['Abella','Bagumbayan Norte','Bagumbayan Sur','Balatas','Cararayan','Carolina','Concepcion Pequeña','Dayangdang','Del Rosario','Dinaga','Igualdad Interior','Lerma','Liboton','Mabolo','Pacol','Panicuason','Peñafrancia','Sabang','San Felipe','San Francisco','San Isidro','Santa Cruz','Tabuco','Tinago','Triangulo'],
    'Iriga City': ['Antipolo','Bagong Sirang','Calzada','Cararayan','Del Rosario','Doña Mercedes','Iriga City Poblacion','La Medalla','La Purisima','Lourdes','Mabini','Macaangay','Magallanes','Pag-asa','Perpetual Help','Salvacion','San Agustin','San Francisco','San Isidro','San Jose','San Juan','San Nicolas','San Roque','Santa Cruz','Santiago','Tinangis'],
    'Masbate City': ['Bapor','Batuhan','Bayombon','Biyong','Bolo','Cagbancala','Canomoy','Cawayan','Centro Poblacion','Danao','Espinosa','Ibingay','Kalipay','Katipunan','Kinamaligan','Malinta','Mapiña','Masbate Viejo','Mobo','Nursery','Pating','Pawa','Quipot','Rizal','San Antonio','San Isidro','San Rafael','Tawad','Tugbo','Usab','Yao'],
    'Sorsogon City': ['Abuyog','Balete','Bitan-o','Buhatan','Cabid-An','Cahiguran','Camayukan','Capuy','Casili','Cawayan','Centro Occidental','Centro Oriental','Del Rosario','Gimaloto','Gubat','Himaao','La Trinidad','Macabog','Magallanes','Panganiban','Panlayaan','Piot','Poblacion','Rawis','San Isidro','Santa Barbara','Tigbao','Tugos','Venturanza'],
  },
  'Region VI': {
    'Iloilo City': ['Arevalo','Baldoza','Bonifacio','Buhang','Buntatala','Cabugao Norte','Cabugao Sur','City Proper','Concepcion-Montes','Cuartero','Danao','Divinagracia','Hibao-an Norte','Hibao-an Sur','Ingore','Jaro','La Paz','Lapuz Norte','Lapuz Sur','Libertad','Luna','Mandurriao','Molo','Nabitasan','Navais','Pale Benedicto Rizal','Poblacion Molo','Progreso','Quintin Salas','San Isidro','San Jose','San Juan','Santo Niño Norte','Santo Niño Sur','Taft Norte','Taft Sur','Taytay','Veterans Village','Yulo Drive','Zamora-Melliza'],
    'Bacolod City': ['Alangilan','Alijis','Banago','Bata','Cabug','Estefania','Felisa','Granada','Handumanan','Mansilingan','Maranon','Montevista','Pahanocoy','Punta Taytay','Singcang-Airport','Sum-ag','Taculing','Tangub','Tasnan','Vista Alegre'],
    'Roxas City': ['Adlawan','Banica','Bolo','Buenavista','Culajao','Culasi','Dumolog','Gabu-an East','Gabu-an West','Dayao','Jumaguicjic','Lanot','Lawaan','Milibili','Mongpong','Olotayan','Punta Cogon','Punta Tabuc','San Jose','Sibaguan','Tanque','Tanza','Tiza'],
    'San Carlos City': ['Quezon','Palampas','Balacson','Barrio Nipa','Buluangan','Codcod','Ermita','Guadalupe','Magticol','Palampas','Prosperidad','Prosperidad I','Prosperidad II','Refugio','San Carlos Poblacion','Suyac'],
    'Escalante City': ['Balintawak','Binaguiohan','Buenavista','Dulao','Hilamonan','Langub','Libertad','Mabini','Nailon','Old Escalante','Proper','Rizal','Rual','Sataon','Tamlang','Tiling','Villahermosa'],
    'Silay City': ['Bagtic','Banga','Bunga','Cansegra','Dancalan','E.B. Magalona Proper','Guinhalaran','Lantad','Luntian','Lupit','Mambulac','Nanca','Patag','Rizal','San Jose','San Juan','Saravia','Tuguisan'],
    'Kabankalan City': ['Alibayog','Anonang','Bagroy','Baliwagan','Binaguiohan','Buenavista','Camansi','Camindangan','Coalicion','Colonia','Dancalan','Ginabuyan','Guincanari','Haba','Hilamonan','Inapoy','Kapitan Ramon','Mag-aba','Malabon','Mambaroto','Mambucal','Oringao','Orong','Paculan','Pagatban','Poblacion','Quirino','Salong','San Juan','Santa Cruz','Tagukon','Tagum','Tailiran','Tolong','Tudturan','Verbena'],
    'La Carlota City': ['Balabag East','Balabag West','Caridad','Ipil','Lalong','Lazareto','Nagasi','Punta Brava','San Miguel','Yubo'],
  },
  'Region VII': {
    'Cebu City': ['Adlaon','Agsungot','Apas','Babag','Bacayan','Banilad','Basak Pardo','Basak San Nicolas','Binaliw','Bonbon','Budlaan','Bulacao','Busay','Calamba','Cambinocot','Capitol Site','Carreta','Cogon Pardo','Cogon Ramos','Day-as','Duljo','Ermita','Guadalupe','Guba','Hippodromo','Inayawan','Kalubihan','Kalunasan','Kamagayan','Kasambagan','Labangon','Lahug','Lorega','Luz','Mabini','Mabolo','Malubog','Mambaling','Pahina Central','Pahina San Nicolas','Pamutan','Pardo','Pari-an','Paril','Pasil','Pit-os','Poblacion Pardo','Pulangbato','Punta Princesa','Rail Road','Sambag I','Sambag II','San Antonio','San Jose','San Nicolas Proper','San Roque','Santa Cruz','Santo Niño','Sawang Calero','Sirao','T. Padilla','Talamban','Taptap','Tejero','Tinago','Tisa','Zapatera'],
    'Mandaue City': ['Alang-alang','Bakilid','Banilad','Basak','Cambaro','Canduman','Casili','Casuntingan','Centro','Cubacub','Guizo','Ibabao-Estancia','Jagobiao','Labogon','Looc','Maguikay','Mahiga','Mantuyong','Opao','Opon','Pakna-an','Pagsabungan','Subangdaku','Tabok','Tawason','Tingub','Tipolo','Umapad'],
    'Lapu-Lapu City': ['Agus','Babag','Bankal','Baring','Basak','Buaya','Calawisan','Canjulao','Caubian','Caw-oy','Dakit','Gun-ob','Ibo','Looc','Mactan','Maribago','Marigondon','Pajac','Pajo','Pakna-an','Poblacion','Punta Engaño','Pusok','Subabasbas','Talima','Tingo','Tungasan'],
    'Tagbilaran City': ['Bool','Booy','Bucana','Calape','Cogon','Dao','Ilisan','Kabatuan','Manga','Mansasa','Poblacion I','Poblacion II','Poblacion III','San Isidro','Taloto','Tiptip','Ubujan'],
    'Toledo City': ['Awihao','Bagakay','Bato','Bunga','Cabitoonan','Calongcalong','Cambang-ug','Camp 8','Canlumampao','Cantabaco','Capitan Claudio','Carbon','Daanglungsod','Don Andres Soriano','Dumlog','General Climaco','Ilihan','Juan Climaco Sr.','Landahan','Luray II','Lutopan','Mag-alwa','Magdugo','Managase','Media Once','Pangamihan','Poog','Poblacion','Quisol','Sagay','Sam-ang','Sangi','Santo Niño','Suclaran','Talavera'],
    'Danao City': ['Bingay','Binlod','Bonotbonot','Danasan','Dungga','Dunggoan','Guinacot','Guinsay','Ibabao','Langosig','Lawaan','Licos','Looc','Magtagobtob','Mano','Pajo','Paypay','Poblacion','Sabang','Sacsac','Sandayong Norte','Sandayong Sur','Santa Rosa','Santican','Sibacan','Suba','Sulangan','Sungay','Tabu','Tigbao','Tolotolo','Tuburan'],
  },
  'Region VIII': {
    'Tacloban City': ['Anibong','Bagacay','Biga','Caibaan','Calanipawan','Campetic','Carayman','Cogon Canas','Diit','Downtown','Marasbaras','New Kawayan','Old Kawayan','Palanog','Salvacion','San Jose','Santo Niño','Tigbao','Utap'],
    'Ormoc City': ['Alegria','Alta Vista','Bagong Buhay','Bagong Silang','Bantigue','Batuan','Bayog','Borok','Bunga','Can-adieng','Can-untog','Cansoso','Cogon','Curva','Danao','Dankias','Dayhagan','Dolores','Domonar','Don Felipe Larrazabal','Donghol','Doña Felisa','Eskaya','Libertad','Lim-ao','Linao','Luna','Mabuhay','Mag-atubang','Magaswi','Magsaysay','Mapgap','Matica-a','Metrostis','Milagro','Moabog','Monterico','Naungan','Pago','Palanit','Pange','Patag','Pilihan','Poblacion','Punta','Quezon','Rajao','Rufina','Sabang Bao','San Antonio','San Jose','San Juan','San Pablo','Santo Niño','Sumag Este','Sumag Norte','Sumag Oeste','Tagaytay','Tambulilid','Tongonan','Tugbong'],
    'Calbayog City': ['Aguit-itan','Bagacay','Bontod','Bugtong','Caglanipawan','Cagsalaosao','Calbayog District','Cag-anahaw','Can-avid','Danao','Gabawan','Hamorawon','Higasaan','Lungib','Maanahaw','Malopalo','Matobato','Nagpapacao','Nijaga','Onion','Palocpoc I','Palocpoc II','Panirangan','Rawis','San Policarpo','Saputan','Somoge','Sudmon','Talahid','Tarabucan','Tinaplacan','Trinidad','Tungao'],
    'Catarman': ['Acacia','Awang','Bagasbas','Barangay 1','Barangay 2','Barangay 3','Barangay 4','Barangay 5','Barangay 6','Barangay 7','Barangay 8','Barangay 9','Barangay 10','Cagbuhangin','Caglanipawan','Calbayog','Cawayan','Cinco','Dalakit','Dinapi-an','Guba','Lagundi','Libas','Mabini','Macagtas','Paigme','San Isidro','San Jose','San Pascual','Santol','Silad','Sudmon','Tabing','Tawiran','Totogon'],
  },
  'Region IX': {
    'Zamboanga City': ['Arena Blanco','Ayala','Baliwasan','Baluno','Boalan','Bolong','Buenavista','Bulanit','Cabaluay','Cabatangan','Cacao','Calarian','Camino Nuevo','Campo Islam','Canelar','Capisan','Cawit','Culianan','Curuan','Dita','Divisoria','Dulian','Guiwan','Kasanyangan','La Paz','Labuan','Lamisahan','Landang Gua','Landang Laum','Lapakan','Latuan','Limaong','Limpapa','Lubigan','Lumayang','Lumbangan','Lunzuran','Maasin','Malagutay','Mampang','Manalipa','Manicahan','Mariki','Mercedes','Muti','Pamucutan','Pangapuyan','Panubigan','Pasobolong','Putik','Recodo','Rio Hondo','Salaan','San Jose Cawa-Cawa','San Jose Gusu','San Roque','Sangali','Santa Barbara','Santa Catalina','Santa Maria','Sinubung','Sinunoc','Talon-Talon','Taluksangay','Tetuan','Tigbalabag','Tigtabon','Tolosa','Tugbungan','Tulungatung','Tumaga','Tumalutab','Victoria','Vitali','Walled City'],
    'Dipolog City': ['Cogon','Dicayas','Diwan','Estaka','Galas','Gulayon','Lugdungan','Miatan','Olingan','Punta','Quezon','Santa Isabel','Santa Filomena','Sicayab Bocana','Sinaman','Tiptip'],
    'Dapitan City': ['Bagting','Banonong','Bansalan Norte','Bansalan Sur','Buburay','Dawo','Dicon','Dizol','Guimputlan','Ilaya','Larayan','Libuton','Linabo','Lubog','Matagobtob','Mutia','Nato','Oyan','Punta Blanca','Sicayab','Sinonoc','Sulangon','Tag-olo','Taguilid','Tamion'],
    'Pagadian City': ['Balangasan','Baloyboan','Banale','Bogo','Bomba','Buenavista','Bulog I','Bulog II','Dampalan','Dao','Datag','Dumagoc','Fatima','Lenienza','Lourdes','Lumbia','Napolan','Narra','New Isabela','New Oroquieta','New Pagadian','New Pitogo','New Zamboanga del Sur','Pedtad','Pina','Poblacion','Rizal','San Francisco','San Pedro','Santa Lucia','Santa Maria','Santo Niño','Sicpao','Tiguma','White Beach'],
  },
  'Region X': {
    'Cagayan de Oro City': ['Agusan','Balulang','Balubal','Bayabas','Baikingon','Bayanga','Besigan','Bonbon','Bugo','Bulua','Canitoan','Carmen','Consolacion','Cugman','Dansolihon','F.S. Catanico','Gusa','Indahag','Iponan','Kauswagan','Lapasan','Lumbia','Macabalan','Macasandig','Mambuaya','Pagatpat','Pagalungan','Patag','Pigsag-an','Puerto','Puntod','San Simon','Tablon','Taglimao','Tagpangi','Tignapoloan','Tumpagon','Tuburan','Nazareth','Camaman-an'],
    'Iligan City': ['Abuno','Acmac','Bagong Silang','Bonbonon','Bunawan','Buru-un','Dalipuga','Del Carmen','Digkilaan','Ditucalan','Dulag','Hinaplanon','Hindang','Kabacsanan','Kalilangan','Kiwalan','Lanipao','Luinab','Mahayahay','Mainit','Mandulog','Maria Cristina','Palao','Panoroganan','Poblacion','Puga-an','Rogongon','San Miguel','San Roque','Santiago','Santo Rosario','Suarez','Tambacan','Tibanga','Tipanoy','Tominobo Proper','Tominobo Upper','Tubod','Ubaldo Laya','Upper Hinaplanon','Villa Verde'],
    'Ozamiz City': ['Aguada','Banadero','Baybay San Roque','Baybay Santa Cruz','Bongbong','Buyot','Calabayan','Carangan','Cogon','Dalapang','Diguan','Dimaluna','Docoy','Gango','Lam-an','Liposong','Litapan','Malaubang','Manaka','Maningcol','Mogcaboc','Padian Mipangi','Palayan','Poblacion I','Poblacion II','Poblacion III','Sinit-an','Tinago'],
    'Gingoog City': ['Agay-ayan','Alagatan','Alubijid','Bakitiw','Baikingon','Balubal','Barangay 1','Barangay 2','Barangay 3','Barangay 4','Barangay 5','Barangay 6','Barangay 7','Barangay 8','Barangay 9','Barangay 10','Bilwang','Biyaak','Bongolalan','Calatcat','Colon','Hinagdanan','Humapon','Kibanban','Kiburiao','Laguindingan','Layawan','Limbalan','Lingating','Lunao','Makahambus','Malimono','Malinao','Manam-ay','Manaol','Mangan-vaca','Matugop','Minalwang','Molocboloc','Nangcaon','Nilupot','Pigsalohan','Poblacion','Puntod','Rosal','Sag-od','Salicoa','Samay','San Isidro','San Jose','Sangay','Soro-soro','Tagpangi','Talisay','Talonogon','Talusan','Tamaisan','Tinambongan','Tinaytayan','Tinubdan','Tomboc','Tong-ohon'],
    'Valencia City': ['Bagontaas','Banlag','Barobo','Batangan','Catumbalon','Colonia','Concepcion','Dahilayan','Danggawan','Dologon','Dumalaguing','Guinoyuran','Hagkol','Kalasungay','Kialdan','Lumbayao','Lumbo','Maasin','Mampayag','Manalog','Manupali','Merangeran','Nabajo','Ninoy Aquino','Pinamaloy','Poblacion','San Carlos','San Isidro','San Juan','Santo Niño','Sugod','Tongantongan','Vintar'],
    'Malaybalay City': ['Aglayan','Bangcud','Busdi','Cabangahan','Casisang','Dalwangan','Imbayao','Indalaza','Kulaman','Laguitas','Linabo','Mambatangan','Mampayag','Managok','Maramag','Miglamin','Nabaliwa','Paitan','Poblacion','Portulin','Puntian','San Jose','San Martin','Santo Niño','Sibucao','Sumpong','Tankulap','Violeta'],
  },
  'Region XI': {
    'Davao City': ['Agdao','Alambre','Alejandra Navarro','Bago Aplaya','Bago Gallera','Bago Oshiro','Baguio Proper','Bangkal','Bantol','Baracatan','Batia','Biao Escuela','Biao Guianga','Biao Joaquin','Binugao','Bucana','Buda','Buhangin Proper','Bunawan Proper','Cabantian','Cadalian','Calinan Proper','Callawa','Camansi','Carmen','Catalunan Grande','Catalunan Pequeño','Catigan','Centro','Colosas','Communal','Daliao','Datu Salumay','Dominga','Dumoy','Eden','Fatima','Gatungan','Gumalang','Gumitan','Ilang','Inayangan','Indangan','Kilate','Lacson','Lamanan','Lampianao','Langub','Leon Garcia Sr.','Lizada','Los Amigos','Losod','Lumiad','Ma-a','Mabuhay','Magsaysay','Magtuod','Mahayag','Malabog','Malagos','Malamba','Manambulan','Mandug','Manuel Guianga','Mapula','Marapangi','Marilog Proper','Matina Aplaya','Matina Biao','Matina Crossing','Matina Pangi','Megkawayan','Mintal','Mudiang','Mulig','New Carmen','New Valencia','Pampanga','Panacan','Panalum','Pandaitan','Pangyan','Paquibato Proper','Paradise Embak','Riverside','Salapawan','Salaysay','Saloy','San Antonio','San Isidro','Santo Niño','Sasa','Sibulan','Sirawan','Sirib','Suawan','Subasta','Sumimao','Tacunan','Tagakpan','Talandang','Talomo Proper','Talomo River','Tamayong','Tambobong','Tamugan','Tapak','Tawan-tawan','Tibungco','Tigatto','Toril Proper','Tugbok Proper','Tungkalan','Ubalde','Utara','Waan','Wangan','Wines'],
    'Tagum City': ['Apokon','Bincungan','Busaon','Canocotan','Cuambogan','La Filipina','Liboganon','Madaum','Magdum','Magugpo East','Magugpo North','Magugpo Poblacion','Magugpo South','Magugpo West','Mankilam','New Balamban','Nueva Fuerza','Pagsabangan','Pandapan','San Agustin','San Isidro','San Miguel','Visayan Village'],
    'Digos City': ['Aplaya','Balabag','Barangay 1','Barangay 2','Barangay 3','Barangay 4','Barangay 5','Barangay 6','Barangay 7','Barangay 8','Fatima','Goma','Igpit','Kapatagan','Kiagot','Lungag','Mahayahay','Matti','Ruparan','San Agustin','San Jose','San Miguel','San Pedro','Santa Cruz','Santo Niño','Sinawilan','Soong','Tiguman','Tres de Mayo','Zone I','Zone II','Zone III'],
    'Panabo City': ['A.O. Floirendo','Buenavista','Cacao','Cagangohan','Consolacion','Dapco','Datu Abdul Dadia','Gredu','J.P. Laurel','Kasilak','Katipunan','Katualan','Kauswagan','Kiotoy','Little Panay','Lower Panaga','Mabunao','Maduao','Malativas','Manay','Nanyo','New Malaga','New Pandan','New Visayas','Quezon','Salvacion','San Francisco','San Nicolas','San Pedro','San Roque','San Vicente','Sangayon','Santo Niño','Santo Tomas','Sindaton','Southern Davao','Tagpore','Tibungol','Upper Licanan','Waterfall'],
    'Mati City': ['Badas','Bobon','Caburan','Camp Domingo Leonor','Central','Dahican','Dao','Don Enrique Lopez','Don Guadalupe Roa','Don Martin Marundan','Don Sergio Osmeña Sr.','Langka','Lawigan','Libudon','Luban','Macambol','Madidis','Manikling','Matiao','Mayo','Sainz','Sanghay','Tagabakid','Tagbaobo','Tagoloanen','Taguibo','Tagum','Union','Wañgo'],
  },
  'Region XII': {
    'General Santos City': ['Apopong','Baluan','Batomelong','Buayan','Bula','Calumpang','City Heights','Conel','Dadiangas East','Dadiangas North','Dadiangas South','Dadiangas West','Fatima','Katangawan','Labangal','Lagao','Ligaya','Mabuhay','Olympog','San Isidro','San Jose','Sinawal','Tambler','Tinagacan','Upper Labay'],
    'Cotabato City': ['Bagua I','Bagua II','Bagua III','Kalanganan I','Kalanganan II','Poblacion I','Poblacion II','Poblacion III','Poblacion IV','Poblacion V','Poblacion VI','Poblacion VII','Poblacion VIII','Rosary Heights I','Rosary Heights II','Rosary Heights III','Rosary Heights IV','Rosary Heights V','Rosary Heights VI','Rosary Heights VII','Rosary Heights VIII','Rosary Heights IX','Rosary Heights X','Rosary Heights XI','Rosary Heights XII','Rosary Heights XIII'],
    'Kidapawan City': ['Amas','Amazion','Balindog','Binoligan','Bituan','Buluan','Gayola','Ginatilan','Ilomavis','Indangan','Junction','Katipunan','Lanao','Lanew','Linangkob','Luvimin','Macabolig','Malinan','Manongol','Marbel','Meochao','Midsayap','Mission','Nunguan','Perez','Poblacion','Puas','Salvacion','San Isidro','San Roque','Santa Cruz','Santo Niño','Sikitan','Singao','Sudapin','Sumbao'],
    'Koronadal City': ['Assumption','Avanceña','Cacub','Caloocan','Carpenter Hill','Concepcion','Esperanza','General Paulino Santos','Mabini','Magsaysay','Namnama','New Pangasinan','Paraiso','Poblacion','San Isidro','San Jose','Sta. Cruz','Sto. Niño','Tañga','Zone I','Zone II','Zone III','Zone IV'],
    'Tacurong City': ['Baras','Buenaflor','Calean','Carmelo','Griño','Kakar','Lambayao','Lancheta','Lower Katungal','Luzong','Magon','Mampising','New Isabela','New Lagao','New Passi','Peligon','Poblacion','San Antonio','San Emmanuel','San Pablo','Upper Katungal'],
  },
  'Region XIII': {
    'Butuan City': ['Agao Proper','Agusan Pequeño','Ambago','Amparo','Ampayon','Anticala','Antongalon','Aupagan','Baan KM 3','Babag','Bading','Bancasi','Banza','Baobaoan','Basag','Bayanihan','Bilay','Bitan-agan','Bit-os','Bobon','Bonbon','Buenavista','Bugsukan','Buhangin','Cabcabon','Camayahan','Dagohoy','Dankias','De Oro','Don Francisco','Doongan','Dulag','Dumalagan','Florida','Imadejas','Kinamlutan','Lemon','Libertad','Los Angeles','Lumbocan','Maguinda','Mahay','Mahayahay','Maibu','Mandamo','Maon','Masao','Maug','Nongnong','Pagatpatan','Pangabugan','Pinamanculan','Port Poyohon','Rajah Soliman','Salvacion','San Ignacio','San Mateo','San Vicente','Sikatuna','Silongan','Sumile','Sumilihon','Tagabaca','Taligaman','Tandang Sora','Tiniwisan','Tungao','Urduja','Villa Kananga'],
    'Surigao City': ['Alegria','Anomar','Bagsag','Banban','Bilabid','Bitaugan','Bonifacio','Buenavista','Cagutsan','Cantiasay','Catadman','Danao','Day-asan','Ipil','Libuak','Lipata','Luna','Mabua','Mabuhay','Mabini','Mapawa','Mapupunta','Nabago','Orok','Poctoy','Poblacion Washington','Sanjay','Sugbay','Togbongon','Trinidad'],
    'Bislig City': ['Bucto','Burboanan','Colonia','Cumawas','Hong Kong','Lawigan','Libuac','Mangagoy','Pagtambok','Poblacion','Tatay','Tumanan'],
    'Tandag City': ['Awasian','Bag-ong Lungsod','Bagong Lungsod','Bioto','Bongtod Pob.','Buenavista','Dao','Dagocdoc','Mabua','Mabuhay','Maharlika','Maibo','Maticdum','Pandanon','Pangi','Quezon','Rosario','San Agustin','Telaje'],
    'Bayugan City': ['Adgawan','Bitan-agan','Buenavista','Bunaguit','Durian','Gupitan','Hamogaway','Katipunan','La Paz','Libertad','Lourdes','Lungib','Mabuhay','Magkiangkang','Mahaba','Maligaya','Malpoc','Marcelina','Nato','Nueva Era','Nugpo','Ormaca','Padiay','Panaytayon','Panoracion','Peñaplata','Pinabacan','Pinagalaan','Puso','Sangay','Santo Niño','Taglatawan','Verdu'],
  },
  'BARMM': {
    'Cotabato City': ['Bagua I','Bagua II','Bagua III','Kalanganan I','Kalanganan II','Poblacion I','Poblacion II','Poblacion III','Poblacion IV','Poblacion V','Poblacion VI','Poblacion VII','Poblacion VIII','Rosary Heights I','Rosary Heights II','Rosary Heights III','Rosary Heights IV'],
    'Marawi City': ['Bacolod-Kalawi','Banggolo Poblacion','Basak Malutlut','Bato Bato','Boganga','Buadi Itowa','Buadi Sacayo','Cadayonan','Dansalan','Datu Naga','East Basak','Emie Punud','Fort','Gadongan','Kapantaran','Kilala','Lilod Madaya','Lilod Saduc','Lomidong','Lumbac Toros','Lumbatan','Lumbayanague','Malimono','Mapantao','Marantao','Marinaut East','Marinaut West','Matampay','Mipaga Proper','Moncado Colony','Moncado Kadingilan','Navarro','Norhaya-Laila','Pagalamatan','Panggao Saduc','Pantaon','Papayan','Pindolonan','Poona Marantao','Pugaan','Raya Madaya I','Raya Madaya II','Raya Saduc','Rorogagus East','Rorogagus Proper','Sabala Manao','Saduc Proper','Sagonsongan','Samporna','Sapad','Sugod Proper','Sumbagpanta','Tamboro'],
    'Isabela City': ['Aguada','Airport','Balatanay','Baluno','Begang','Binuangan','Busay','Cabunbata','Carbon','Calvario','Diki','Isabela Proper','Kapatagan','Lanote','Luketon','Marang','Port Area','Riverside','San Rafael','Santa Barbara','Seaside','Sunrise Village','Sumagdang','Sunset Village','Tamuk','Tungawan'],
    'Lamitan City': ['Arco','Baimbing','Balagtasan','Balas','Bohebao','Bongao Proper','Bungcal','Cabobo','Concepcion','Fuente','Hara','Katipunan','Kiran','Lebbingan','Liboran','Luksumbung','Lumbayao','Lungan I','Lungan II','Magulalung','Matarling','Membuay','Menzi','Moh. Buiok','Pag-asa','Pandan','Pangasahan','Pansul','Parian','Patikul','Sabong','Tampalan','Tairan','Tubigan','Tuburan','Ulitan','Waagan','Zambowood'],
    'Jolo': ['Asturias','Bus-Bus','Chinese Pier','Chinese Village','Cato','Coto','Kagay','Latih','Losimbatan','Lupah-Sug','Mahal Sapi','Masjid Julkanain','Paiksa','Poblacion I','Poblacion II','Poblacion III','Poblacion IV','Tulay','Upper Sambuloy','Walled City Jolo'],
  },
};

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _usernameController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  final _streetController = TextEditingController();

  bool _isLoading = false;
  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;

  String _selectedGender = 'Male';
  String _selectedMonth = 'Jan';
  int _selectedDay = 1;
  int _selectedYear = 2000;

  String _selectedRegion = 'NCR';
  String? _selectedCity;
  String? _selectedBarangay;

  List<String> get _cities =>
      _phGeoData[_selectedRegion]?.keys.toList() ?? [];

  List<String> get _barangays {
    final city = _selectedCity;
    if (city == null) return [];
    return List<String>.from(_phGeoData[_selectedRegion]?[city] ?? []);
  }

  bool _isStudentDHH = false;
  bool _isStudentHearing = false;
  bool _isFacultyEducator = false;
  bool _isInterpreter = false;
  bool _isGeneralPublic = false;

  Timer? _verificationTimer;
  Timer? _cleanupTimer;

  final List<String> _regions = [
    'NCR','CAR','Region I','Region II','Region III','Region IV-A',
    'Region IV-B','Region V','Region VI','Region VII','Region VIII',
    'Region IX','Region X','Region XI','Region XII','Region XIII','BARMM'
  ];

  void _onRegionChanged(String? value) {
    setState(() {
      _selectedRegion = value!;
      _selectedCity = null;
      _selectedBarangay = null;
    });
  }

  void _onCityChanged(String? value) {
    setState(() {
      _selectedCity = value;
      _selectedBarangay = null;
    });
  }

  @override
  void dispose() {
    _verificationTimer?.cancel();
    _cleanupTimer?.cancel();
    _nameController.dispose();
    _emailController.dispose();
    _usernameController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    _streetController.dispose();
    super.dispose();
  }

  bool isValidGmail(String email) {
    final trimmed = email.trim().toLowerCase();
    return trimmed.endsWith('@gmail.com') && trimmed.length > 10;
  }

  List<String> get _selectedUserTypes {
    final types = <String>[];
    if (_isStudentDHH) types.add('Student (DHH)*');
    if (_isStudentHearing) types.add('Student (Hearing)');
    if (_isFacultyEducator) types.add('Faculty/Educator');
    if (_isInterpreter) types.add('Interpreter');
    if (_isGeneralPublic) types.add('General Public');
    return types;
  }

  Future<void> _handleRegister() async {
    if (!_formKey.currentState!.validate()) return;

    if (_selectedCity == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Please select a city.'), backgroundColor: Colors.red));
      return;
    }
    if (_selectedBarangay == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Please select a barangay.'), backgroundColor: Colors.red));
      return;
    }
    if (!(_isStudentDHH || _isStudentHearing || _isFacultyEducator || _isInterpreter || _isGeneralPublic)) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Please select at least one User Type.'), backgroundColor: Colors.red));
      return;
    }

    final email = _emailController.text.trim();
    final password = _passwordController.text.trim();

    setState(() => _isLoading = true);

    try {
      UserCredential userCredential =
          await FirebaseAuth.instance.createUserWithEmailAndPassword(email: email, password: password);

      final userData = {
        'name': _nameController.text.trim(),
        'email': email,
        'username': _usernameController.text.trim().toLowerCase(),
        'gender': _selectedGender,
        'dateOfBirth': '$_selectedMonth $_selectedDay, $_selectedYear',
        'region': _selectedRegion,
        'city': _selectedCity,
        'barangay': _selectedBarangay,
        'street': _streetController.text.trim(),
        'userTypes': _selectedUserTypes,
        'verified': false,
        'isActive': true,
        'accountStatus': 'pending_verification',
        'createdAt': FieldValue.serverTimestamp(),
        'lastUpdated': FieldValue.serverTimestamp(),
        'profileComplete': false,
        'lessonsCompleted': 0,
        'quizzesCompleted': 0,
        'totalScore': 0,
        'learningStreak': 0,
        'lastLoginDate': null,
        'notificationsEnabled': true,
        'darkModeEnabled': false,
        'soundEnabled': true,
        'profileImageUrl': '',
        'level': 'Beginner',
        'badges': [],
        'achievements': [],
      };

      await FirebaseFirestore.instance.collection('pending_users').doc(userCredential.user!.uid).set(userData);

      try {
        await userCredential.user?.sendEmailVerification();
      } catch (e) {
        debugPrint('Verification email error: $e');
      }

      if (mounted) {
        setState(() => _isLoading = false);
        _showVerificationDialog(email);
        _startVerificationCheck(userCredential.user);
        _startCleanupTimer(userCredential.user);
      }
    } on FirebaseAuthException catch (e) {
      String msg;
      switch (e.code) {
        case 'email-already-in-use': msg = 'This email is already registered'; break;
        case 'weak-password': msg = 'Password is too weak'; break;
        default: msg = e.message ?? 'Registration failed';
      }
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg), backgroundColor: Colors.red));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _startVerificationCheck(User? user) {
    _verificationTimer = Timer.periodic(const Duration(seconds: 3), (timer) async {
      try {
        await user?.reload();
        final current = FirebaseAuth.instance.currentUser;
        if (current?.emailVerified == true) {
          timer.cancel();
          _cleanupTimer?.cancel();
          await FirebaseFirestore.instance.collection('pending_users').doc(current!.uid).update({'verified': true, 'accountStatus': 'active', 'verifiedAt': FieldValue.serverTimestamp()});
          final snap = await FirebaseFirestore.instance.collection('pending_users').doc(current.uid).get();
          await FirebaseFirestore.instance.collection('users').doc(current.uid).set(snap.data()!);
          await FirebaseFirestore.instance.collection('pending_users').doc(current.uid).delete();
          if (mounted) {
            Navigator.of(context).pop();
            ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Row(children: [Icon(Icons.check_circle, color: Colors.white), SizedBox(width: 12), Expanded(child: Text('Email verified! Please login.'))]), backgroundColor: Colors.green, duration: Duration(seconds: 4)));
            await FirebaseAuth.instance.signOut();
            // ignore: use_build_context_synchronously
            Navigator.of(context).pop();
          }
        }
      } catch (e) { debugPrint('Verification error: $e'); }
    });
  }

  void _startCleanupTimer(User? user) {
    _cleanupTimer = Timer(const Duration(minutes: 10), () async {
      try {
        await user?.reload();
        final current = FirebaseAuth.instance.currentUser;
        if (current?.emailVerified == false) {
          await FirebaseFirestore.instance.collection('pending_users').doc(current!.uid).delete();
          await current.delete();
          if (mounted) {
            _verificationTimer?.cancel();
            Navigator.of(context).pop();
            ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Verification timeout. Please register again.'), backgroundColor: Colors.orange));
          }
        }
      } catch (e) { debugPrint('Cleanup error: $e'); }
    });
  }

  void _showVerificationDialog(String email) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => WillPopScope(
        onWillPop: () async => false,
        child: AlertDialog(
          backgroundColor: KawAIColors.cream,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Row(children: [
            Container(padding: const EdgeInsets.all(8), decoration: BoxDecoration(color: KawAIColors.softGold.withOpacity(0.28), shape: BoxShape.circle), child: const Icon(Icons.mark_email_read, color: KawAIColors.gold, size: 28)),
            const SizedBox(width: 12),
            const Expanded(child: Text('Verify Your Email', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: KawAIColors.deepTeal))),
          ]),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            const CircularProgressIndicator(valueColor: AlwaysStoppedAnimation<Color>(KawAIColors.gold)),
            const SizedBox(height: 24),
            const Text('A verification email has been sent to:', style: TextStyle(fontSize: 14, color: KawAIColors.mutedInk), textAlign: TextAlign.center),
            const SizedBox(height: 8),
            Text(email, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: KawAIColors.deepTeal), textAlign: TextAlign.center),
            const SizedBox(height: 20),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(color: KawAIColors.mist.withOpacity(0.92), borderRadius: BorderRadius.circular(12), border: Border.all(color: KawAIColors.softGold.withOpacity(0.7))),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [const Icon(Icons.info_outline, color: KawAIColors.deepTeal, size: 20), const SizedBox(width: 8), Text('Waiting for verification…', style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: KawAIColors.deepTeal))]),
                const SizedBox(height: 12),
                _buildStep('1', 'Check your Gmail inbox'),
                _buildStep('2', 'Open the verification email'),
                _buildStep('3', 'Click the verification link'),
                _buildStep('4', 'Wait for automatic login'),
                const SizedBox(height: 8),
                Container(padding: const EdgeInsets.all(8), decoration: BoxDecoration(color: KawAIColors.softGold.withOpacity(0.18), borderRadius: BorderRadius.circular(8)),
                  child: const Row(children: [Icon(Icons.warning_amber_rounded, color: KawAIColors.gold, size: 18), SizedBox(width: 8), Expanded(child: Text('Check spam folder if not in inbox', style: TextStyle(fontSize: 11, color: KawAIColors.ink)))])),
              ]),
            ),
          ]),
          actions: [
            TextButton.icon(
              onPressed: () async {
                try {
                  await FirebaseAuth.instance.currentUser?.sendEmailVerification();
                  if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Verification email resent!'), backgroundColor: Colors.green));
                } catch (e) {
                  if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red));
                }
              },
              icon: const Icon(Icons.refresh),
              label: const Text('Resend Email'),
              style: TextButton.styleFrom(foregroundColor: KawAIColors.deepTeal),
            ),
            TextButton.icon(
              onPressed: () async {
                _verificationTimer?.cancel();
                _cleanupTimer?.cancel();
                try {
                  final user = FirebaseAuth.instance.currentUser;
                  if (user != null) { await FirebaseFirestore.instance.collection('pending_users').doc(user.uid).delete(); await user.delete(); }
                  await FirebaseAuth.instance.signOut();
                } catch (_) { await FirebaseAuth.instance.signOut(); }
                if (context.mounted) { Navigator.of(context).pop(); Navigator.of(context).pop(); }
              },
              icon: const Icon(Icons.close),
              label: const Text('Cancel'),
              style: TextButton.styleFrom(foregroundColor: KawAIColors.gold),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStep(String number, String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(children: [
        Container(width: 24, height: 24, decoration: const BoxDecoration(color: KawAIColors.gold, shape: BoxShape.circle), child: Center(child: Text(number, style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold)))),
        const SizedBox(width: 10),
        Expanded(child: Text(text, style: const TextStyle(fontSize: 13, color: KawAIColors.ink))),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: KawAIColors.deepTeal,
      appBar: AppBar(
        backgroundColor: KawAIColors.deepTeal,
        elevation: 0,
        leading: IconButton(icon: const Icon(Icons.arrow_back, color: Colors.white), onPressed: () => Navigator.pop(context)),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(child: Column(children: [
                  Image.asset('assets/icon.png', height: 72, width: 72,
                      errorBuilder: (_, __, ___) => Container(height: 72, width: 72, decoration: BoxDecoration(color: KawAIColors.softGold.withOpacity(0.2), borderRadius: BorderRadius.circular(16)), child: const Icon(Icons.sign_language, size: 44, color: KawAIColors.softGold))),
                  const SizedBox(height: 8),
                  const Text('KawAI', style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold, color: Colors.white, letterSpacing: 1.2)),
                  const SizedBox(height: 2),
                  Text('Your AI Sign Language translator.', style: TextStyle(fontSize: 12, color: KawAIColors.softGold.withOpacity(0.95))),
                ])),
                const SizedBox(height: 28),

                _field('Name', _nameController),
                const SizedBox(height: 14),

                _dropdown('Gender', ['Male', 'Female', 'Other'], _selectedGender, (v) => setState(() => _selectedGender = v!)),
                const SizedBox(height: 14),

                _label('Date of Birth'),
                const SizedBox(height: 6),
                Row(children: [
                  Expanded(child: _dropdownRaw(['Jan','Feb','Mar','Apr','May','Jun','Jul','Aug','Sep','Oct','Nov','Dec'], _selectedMonth, (v) => setState(() => _selectedMonth = v!))),
                  const SizedBox(width: 8),
                  Expanded(child: _dropdownRaw(List.generate(31, (i) => '${i + 1}'), '$_selectedDay', (v) => setState(() => _selectedDay = int.parse(v!)))),
                  const SizedBox(width: 8),
                  Expanded(child: _dropdownRaw(List.generate(100, (i) => '${2025 - i}'), '$_selectedYear', (v) => setState(() => _selectedYear = int.parse(v!)))),
                ]),
                const SizedBox(height: 14),

                _dropdown('Region', _regions, _selectedRegion, _onRegionChanged),
                const SizedBox(height: 14),

                _label('City / Municipality'),
                const SizedBox(height: 6),
                _cities.isEmpty
                    ? _disabledField('Select a region first')
                    : _dropdownRaw(_cities, _selectedCity, _onCityChanged, hint: 'Select city'),
                const SizedBox(height: 14),

                _label('Barangay'),
                const SizedBox(height: 6),
                _barangays.isEmpty
                    ? _disabledField(_selectedCity == null ? 'Select a city first' : 'Loading barangays...')
                    : _dropdownRaw(_barangays, _selectedBarangay, (v) => setState(() => _selectedBarangay = v), hint: 'Select barangay'),
                const SizedBox(height: 14),

                _field('Street', _streetController),
                const SizedBox(height: 14),
                _field('Email', _emailController, keyboardType: TextInputType.emailAddress),
                const SizedBox(height: 14),
                _field('Username', _usernameController),
                const SizedBox(height: 14),
                _field('Password', _passwordController, isPassword: true, obscureText: _obscurePassword, onToggle: () => setState(() => _obscurePassword = !_obscurePassword)),
                const SizedBox(height: 14),
                _field('Confirm Password', _confirmPasswordController, isPassword: true, obscureText: _obscureConfirmPassword, onToggle: () => setState(() => _obscureConfirmPassword = !_obscureConfirmPassword)),
                const SizedBox(height: 20),

                _label('User Type'),
                const SizedBox(height: 8),
                _checkboxTile('Student (DHH)*', _isStudentDHH, (v) => setState(() => _isStudentDHH = v!)),
                _checkboxTile('Student (Hearing)', _isStudentHearing, (v) => setState(() => _isStudentHearing = v!)),
                _checkboxTile('Faculty/Educator', _isFacultyEducator, (v) => setState(() => _isFacultyEducator = v!)),
                _checkboxTile('Interpreter', _isInterpreter, (v) => setState(() => _isInterpreter = v!)),
                _checkboxTile('General Public', _isGeneralPublic, (v) => setState(() => _isGeneralPublic = v!)),
                Padding(
                  padding: const EdgeInsets.only(left: 4, top: 4, bottom: 20),
                  child: Text('*Deaf or hard-of-hearing', style: TextStyle(color: KawAIColors.softGold.withOpacity(0.8), fontSize: 11, fontStyle: FontStyle.italic)),
                ),

                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: ElevatedButton(
                    onPressed: _isLoading ? null : _handleRegister,
                    style: ElevatedButton.styleFrom(backgroundColor: KawAIColors.gold, foregroundColor: KawAIColors.deepTeal, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
                    child: _isLoading
                        ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(color: KawAIColors.deepTeal, strokeWidth: 2))
                        : const Text('Proceed', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                  ),
                ),
                const SizedBox(height: 24),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _label(String text) => Text(text, style: const TextStyle(color: KawAIColors.softGold, fontSize: 14));

  Widget _disabledField(String hint) => Container(
    height: 48,
    decoration: BoxDecoration(color: KawAIColors.cream.withOpacity(0.45), borderRadius: BorderRadius.circular(8)),
    alignment: Alignment.centerLeft,
    padding: const EdgeInsets.symmetric(horizontal: 14),
    child: Text(hint, style: const TextStyle(color: KawAIColors.mutedInk, fontSize: 14)),
  );

  Widget _field(String label, TextEditingController controller,
      {bool isPassword = false, bool obscureText = false, VoidCallback? onToggle, TextInputType? keyboardType, bool isRequired = true}) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _label(label),
      const SizedBox(height: 6),
      Container(
        decoration: BoxDecoration(color: KawAIColors.cream, borderRadius: BorderRadius.circular(8)),
        child: TextFormField(
          controller: controller,
          obscureText: isPassword && obscureText,
          style: const TextStyle(color: KawAIColors.ink),
          keyboardType: keyboardType,
          decoration: InputDecoration(
            border: InputBorder.none,
            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            suffixIcon: isPassword ? IconButton(icon: Icon(obscureText ? Icons.visibility_off : Icons.visibility, color: KawAIColors.gold), onPressed: onToggle) : null,
          ),
          validator: (value) {
            if (!isRequired && (value == null || value.isEmpty)) return null;
            if (value == null || value.isEmpty) return 'This field is required';
            if (label == 'Email' && !isValidGmail(value)) return 'Please use a valid Gmail address';
            if (label == 'Password' && value.length < 6) return 'Password must be at least 6 characters';
            if (label == 'Confirm Password' && value != _passwordController.text) return 'Passwords do not match';
            if (label == 'Username' && value.length < 3) return 'Username must be at least 3 characters';
            return null;
          },
        ),
      ),
    ]);
  }

  Widget _dropdown(String label, List<String> items, String value, Function(String?) onChanged) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _label(label),
      const SizedBox(height: 6),
      _dropdownRaw(items, value, onChanged),
    ]);
  }

  Widget _dropdownRaw(List<String> items, String? value, Function(String?) onChanged, {String? hint}) {
    final safeValue = items.contains(value) ? value : null;
    return Container(
      decoration: BoxDecoration(color: KawAIColors.cream, borderRadius: BorderRadius.circular(8)),
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: DropdownButton<String>(
        value: safeValue,
        hint: hint != null ? Text(hint, style: const TextStyle(color: KawAIColors.mutedInk)) : null,
        isExpanded: true,
        style: const TextStyle(color: KawAIColors.ink),
        dropdownColor: KawAIColors.cream,
        iconEnabledColor: KawAIColors.gold,
        underline: const SizedBox(),
        items: items.map((e) => DropdownMenuItem(value: e, child: Text(e, overflow: TextOverflow.ellipsis))).toList(),
        onChanged: onChanged,
      ),
    );
  }

  Widget _checkboxTile(String title, bool value, Function(bool?) onChanged) {
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      decoration: BoxDecoration(
        color: KawAIColors.cream.withOpacity(0.12),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: value ? KawAIColors.gold : Colors.transparent, width: 1.5),
      ),
      child: CheckboxListTile(
        dense: true,
        title: Text(title, style: const TextStyle(color: Colors.white, fontSize: 14)),
        value: value,
        onChanged: onChanged,
        activeColor: KawAIColors.gold,
        checkColor: KawAIColors.deepTeal,
        controlAffinity: ListTileControlAffinity.leading,
      ),
    );
  }
}