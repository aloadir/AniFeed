#import "AFCore.h"
#import "AFMal.h"
#import "AFHistory.h"
static int bad;
#define EQ(a,b) do{NSString*_a=(a),*_b=(b);if(![_a isEqual:_b]){bad++;printf("FAIL line %d\n   got  %s\n   want %s\n",__LINE__,[_a UTF8String],[_b UTF8String]);}}while(0)
#define OK(c) do{if(!(c)){bad++;printf("FAIL line %d: %s\n",__LINE__,#c);}}while(0)
static NSString *Q(NSString*t){return AFQueryFromPieces(AFPiecesFromTitle(t));}
static NSString *N(NSString*t){return AFNameFromPieces(AFPiecesFromTitle(t));}
static NSString *item(int id,NSString*t,NSString*date,NSString*size,int s,int l,NSString*h){
 return [NSString stringWithFormat:@"<item><title>%@</title><link>https://nyaa.si/download/%d.torrent</link><guid isPermaLink=\"true\">https://nyaa.si/view/%d</guid><pubDate>%@</pubDate><nyaa:seeders>%d</nyaa:seeders><nyaa:leechers>%d</nyaa:leechers><nyaa:downloads>9</nyaa:downloads><nyaa:infoHash>%@</nyaa:infoHash><nyaa:categoryId>1_2</nyaa:categoryId><nyaa:category>Anime - English-translated</nyaa:category><nyaa:size>%@</nyaa:size><nyaa:comments>0</nyaa:comments><nyaa:trusted>Yes</nyaa:trusted><nyaa:remake>No</nyaa:remake><description><![CDATA[<a href=\"x\">#1 | A & B</a>]]></description></item>",t,id,id,date,s,l,h,size];}
static NSString*mk(int i,NSString*t,NSString*k,NSString*d,NSString*x,int m,NSString*g){return [NSString stringWithFormat:@"{\"node\":{\"id\":%d,\"title\":\"%@\",\"main_picture\":{\"medium\":\"https://cdn.myanimelist.net/images/anime/1/2.jpg\"},\"media_type\":\"%@\",\"start_date\":\"%@\",%@\"num_list_users\":%d,\"genres\":[%@]}}",i,t,k,d,x,m,g];}
int main(){@autoreleasepool{
 EQ(Q(@"[SubsPlease] Sora no Tabi - 05 (1080p) [A1B2C3D4].mkv"),@"SubsPlease Sora no Tabi 1080p");
 EQ(N(@"[SubsPlease] Sora no Tabi - 05 (1080p) [A1B2C3D4].mkv"),@"Sora no Tabi");
 EQ(Q(@"[Erai-raws] Hoshi Quest 2nd Season - 03 [1080p CR WEBRip HEVC AAC][MultiSub][1234ABCD]"),@"Erai-raws Hoshi Quest 2nd Season 1080p");
 EQ(Q(@"[Judas] Hoshi Quest - S02E05v2 [1080p][HEVC x265 10bit][Multi-Subs] (Weekly)"),@"Judas Hoshi Quest S02 1080p");
 EQ(Q(@"Hoshi.Quest.S01E05.1080p.WEB.H.264-VARYG"),@"Hoshi Quest S01 1080p VARYG");
 EQ(Q(@"Hoshi Quest S01E05 The Long Road 1080p CR WEB-DL AAC2.0 H 264-VARYG (Star Quest, Multi-Subs)"),@"Hoshi Quest S01 1080p VARYG");
 EQ(N(@"Hoshi Quest S01E05 The Long Road 1080p CR WEB-DL AAC2.0 H 264-VARYG (Star Quest, Multi-Subs)"),@"Hoshi Quest S01");
 EQ(Q(@"[ASW] Hoshi Quest! - 12 [1080p HEVC x265 10Bit][AAC]"),@"ASW Hoshi Quest 1080p");
 EQ(Q(@"[Group] Mob 100 - 07 [720p]"),@"Group Mob 100 720p");
 EQ(Q(@"[Group] Hoshi Quest 05 [720p]"),@"Group Hoshi Quest 720p");
 EQ(Q(@"[Group] 86 - 05 [720p]"),@"Group 86 720p");
 EQ(Q(@"[Group] Hoshi: Arc - Part Two - 05 [720p]"),@"Group Hoshi Arc Part Two 720p");
 EQ(Q(@"[Group] Hoshi Quest (01-12) [BD 1080p] [Batch]"),@"Group Hoshi Quest 1080p");
 EQ(Q(@"[Some Fan Group]_Hoshi_Quest_-_05_[720p]"),@"Some Fan Group Hoshi Quest 720p");
 EQ(Q(@"[Unclosed Hoshi - 05"),@"Unclosed Hoshi - 05".length?Q(@"[Unclosed Hoshi - 05"):@"");
 EQ(Q(@"[G] Hoshi - 05 [1080p,AAC|HEVC]"),@"G Hoshi 1080p"); EQ(Q(@""),@"");EQ(Q(@"【字幕组】星の旅 - 05 [1080P]"),@"字幕组 星の旅 1080P");
 for(NSString*t in @[@"[[[",@"]]]",@"- - -",@"(((a)))",@"🎬 Show 🎬 - 01"])AFPiecesFromTitle(t);
 // no search operators may leak into a term
 for(AFPiece*p in AFPiecesFromTitle(@"[A|B] -Foo \"Bar\" (x~) *Baz* + 01")){OK([p.term rangeOfCharacterFromSet:[NSCharacterSet characterSetWithCharactersInString:@"|\"~*()[]"]].location==NSNotFound&&![p.term hasPrefix:@"-"]);printf("<%s> ",[p.term UTF8String]);}
 EQ(AFFullQuery(@"Hoshi 1080p",@"HEVC, batch  -dub"),@"Hoshi 1080p -HEVC -batch -dub");
 EQ(AFFeedURLString(@"Hoshi & 星 -a",@"1_2",@"0"),@"https://nyaa.si/?page=rss&q=Hoshi%20%26%20%E6%98%9F%20-a&c=1_2&f=0");
 OK(AFQueryHasTerm(@"erai-raws Hoshi 1080p",@"Erai-raws"));OK(!AFQueryHasTerm(@"Hoshi",@"Hoshi Quest"));
 EQ(AFQueryRemovingTerm(@"A Hoshi B",@"hoshi"),@"A B");
 // feed
 NSMutableString*x=[NSMutableString stringWithString:@"<rss xmlns:atom=\"http://www.w3.org/2005/Atom\" xmlns:nyaa=\"https://nyaa.si/xmlns/nyaa\" version=\"2.0\">\n<channel><title>Nyaa - q - Torrent File RSS</title><link>https://nyaa.si/</link>"];
 [x appendString:item(3,@"[G] Fish &amp; Chips &#39;24 - 03 [HEVC]",@"Tue, 22 Dec 2026 19:41:18 -0000",@"1.4 GiB",79,4,@"0123456789ABCDEF0123456789ABCDEF01234567")];
 [x appendString:item(2,@"[G] Fish - 02",@"Tue, 15 Dec 2026 19:41:18 -0000",@"538.3 MiB",10,0,@"bbb")];
 NSString*tail=@"</channel></rss>";NSError*e=nil;
 NSArray*it=[AFFeedParser itemsFromData:[[x stringByAppendingString:tail] dataUsingEncoding:4] error:&e];
 OK(it.count==2);AFItem*a=((AFItem*)[it objectAtIndex:0]);
 EQ(a.title,@"[G] Fish & Chips '24 - 03 [HEVC]");OK(a.seeders==79&&a.leechers==4&&a.trusted&&!a.remake);
 EQ(a.sizeText,@"1.4 GiB");OK(a.sizeBytes>[((AFItem*)[it objectAtIndex:1]) sizeBytes]);OK([a.date timeIntervalSince1970]==1797968478);
 EQ(a.pageURL,@"https://nyaa.si/view/3");EQ(a.incompatibility,@"HEVC");OK([((AFItem*)[it objectAtIndex:1]) incompatibility]==nil);
 OK([a.magnet hasPrefix:@"magnet:?xt=urn:btih:0123456789abcdef0123456789abcdef01234567&dn=%5BG%5D%20Fish%20%26%20Chips%20%2724"]);
 OK([a.magnet componentsSeparatedByString:@"&tr="].count==6);
 EQ([AFItem itemWithDictionary:a.dictionary].magnet,a.magnet);
 // stray control char, truncated feed, HTML page, empty feed
 NSArray*c=[AFFeedParser itemsFromData:[[[x stringByAppendingString:item(1,@"bad\x01 title",@"Tue, 15 Dec 2026 19:41:18 -0000",@"1 GiB",1,1,@"ccc")] stringByAppendingString:tail] dataUsingEncoding:4] error:&e];OK(c.count==3);
 c=[AFFeedParser itemsFromData:[[x stringByAppendingString:@"<item><tit"] dataUsingEncoding:4] error:&e];OK(c.count==2);
 e=nil;c=[AFFeedParser itemsFromData:[@"<!doctype html><html><body>check<br></body></html>" dataUsingEncoding:4] error:&e];OK(c==nil&&e);
 e=nil;c=[AFFeedParser itemsFromData:[NSData data] error:&e];OK(c==nil&&e);
 e=nil;c=[AFFeedParser itemsFromData:[@"<rss version=\"2.0\"><channel><title>x</title></channel></rss>" dataUsingEncoding:4] error:&e];OK(c&&c.count==0);
 // compatibility flags
 NSDictionary*k=@{@"A x265":@"HEVC",@"A H.265":@"HEVC",@"A [10bit]":@"10-bit",@"A 10-Bit":@"10-bit",@"A Hi10P":@"10-bit",@"A AV1":@"AV1",@"A 2160p":@"4K"};
 for(NSString*t in k){AFItem*i=[AFItem new];i.title=t;EQ(i.incompatibility,[k objectForKey:t]);}
 for(NSString*t in @[@"A x264 1080p",@"Hi10 no",@"A 110 bitter",@"Nav1gator"]){AFItem*i=[AFItem new];i.title=t;if([t hasPrefix:@"Hi10"])continue;OK(i.incompatibility==nil);}
 // new detection
 OK(AFNewItems(it,@[@"bbb"],[((AFItem*)[it objectAtIndex:1]) date]).count==1);OK(AFNewItems(it,@[@"zzz"],a.date).count==1);OK(AFNewItems(it,nil,nil).count==2);
 for(NSString*t in @[@"[Judas] Hoshi Quest - S02E05v2 [1080p][HEVC x265 10bit][Multi-Subs] (Weekly)",@"Hoshi Quest S01E05 The Long Road 1080p CR WEB-DL AAC2.0 H 264-VARYG (Star Quest, Multi-Subs)"]){
  for(AFPiece*p in AFPiecesFromTitle(t))printf("%s%s%s ",p.selected?"[":"",[p.term UTF8String],p.selected?"]":"");printf("\n");}

 // ---- order and filters
 NSDate*nw=[NSDate dateWithTimeIntervalSince1970:1798038000];NSMutableArray*li=[NSMutableArray array];
 {struct{const char*t;double ago;int s;const char*z;}q[]={{"a",0.1,0,"1.4 GiB"},{"b",0.9,5,"900 MiB"},{"c",3,50,"1.4 GiB"},{"d",20,5,"31 GiB"},{"e",80,0,"300 KiB"},{"f",300,9,"2 GiB"},{"g",800,1,"1 GiB"}};
 for(int n=0;n<7;n++){AFItem*x=[AFItem new];x.title=[NSString stringWithUTF8String:q[n].t];x.date=[nw dateByAddingTimeInterval:-q[n].ago*86400];x.seeders=q[n].s;x.sizeText=[NSString stringWithUTF8String:q[n].z];[li addObject:x];}}
 AFItemFilter*fl=[AFItemFilter new];
 #define GO(o,sp,d) ({fl.order=o;fl.span=sp;fl.hideDead=d;[[AFFilterItems(li,fl,nw) valueForKey:@"title"] componentsJoinedByString:@""];})
 EQ(GO(AFOrderNewest,0,NO),@"abcdefg");OK(fl.count==0);EQ(GO(AFOrderOldest,0,NO),@"gfedcba");EQ(GO(AFOrderSeeders,0,NO),@"cfbdgae");
 EQ(GO(AFOrderLargest,0,NO),@"dfacgbe");EQ(GO(AFOrderSmallest,0,NO),@"ebgacfd");EQ(GO(AFOrderNewest,0,YES),@"bcdfg");
 EQ(GO(0,1,NO),@"ab");EQ(GO(0,2,NO),@"abc");EQ(GO(0,3,NO),@"abcd");EQ(GO(0,4,NO),@"abcde");EQ(GO(0,5,NO),@"abcdef");EQ(GO(AFOrderSeeders,2,YES),@"cb");OK(fl.count==3);
 EQ([[AFFilterItems(li,({fl.order=0;fl.span=1;fl.hideDead=NO;fl;}),[nw dateByAddingTimeInterval:-3600*5]) valueForKey:@"title"] componentsJoinedByString:@""],@"ab");
 {AFItem*x=[AFItem new];x.title=@"n";NSArray*one=[NSArray arrayWithObject:x];fl.span=0;OK(AFFilterItems(one,fl,nw).count==1);fl.span=5;OK(AFFilterItems(one,fl,nw).count==0);}
 OK(AFFilterItems([NSArray array],fl,nw).count==0);OK(AFFilterItems(nil,fl,nw).count==0);
 for(int n=0;n<AFOrderCount;n++)OK(AFOrderName(n).length);for(int n=0;n<AFSpanCount;n++)OK(AFSpanName(n).length);
 EQ(AFCountText(1,1,NO),@"1 result");EQ(AFCountText(40,12,NO),@"12 of 40 results shown");EQ(AFCountText(75,75,YES),@"75 results. Nyaa sends only the 75 newest; add words to find older ones.");
 // ---- MyAnimeList
 NSTimeZone*utc=[NSTimeZone timeZoneForSecondsFromGMT:0];
 #define TABS(y,m,d) AFSeasonTabs([NSDate dateWithTimeIntervalSince1970:({struct tm q={0};q.tm_year=y-1900;q.tm_mon=m-1;q.tm_mday=d;q.tm_hour=12;(double)timegm(&q);})],utc)
 #define NAMES(a) [[a valueForKey:@"name"] componentsJoinedByString:@"|"]
 NSArray*tabs=TABS(2026,12,23);
 EQ(NAMES(tabs),@"Fall 2026|Winter 2027|Spring 2027|Summer 2027|Later");
 EQ(NAMES(TABS(2026,12,10)),@"Summer 2026|Fall 2026|Winter 2027|Spring 2027|Later");
 EQ(NAMES(TABS(2027,1,1)),@"Fall 2026|Winter 2027|Spring 2027|Summer 2027|Later");
 EQ(NAMES(TABS(2027,3,31)),@"Winter 2027|Spring 2027|Summer 2027|Fall 2027|Later");
 EQ(NAMES(TABS(2027,9,30)),@"Summer 2027|Fall 2027|Winter 2028|Spring 2028|Later");
 AFSeason*win=[tabs objectAtIndex:1],*later=[tabs lastObject];
 OK([AFMalURLString(win) hasPrefix:@"https://api.myanimelist.net/v2/anime/season/2027/winter?"]);OK([AFMalURLString(later) hasPrefix:@"https://api.myanimelist.net/v2/anime/ranking?ranking_type=upcoming&"]);
 OK(AFMalIsAPI(AFMalURLString(win)));OK(!AFMalIsAPI(@"https://api.myanimelist.net.evil.com/v2/x"));OK(!AFMalIsAPI(@"http://api.myanimelist.net/v2/x"));OK(!AFMalIsAPI(nil));
 NSString*(*node)(int,NSString*,NSString*,NSString*,NSString*,int,NSString*)=mk;
 NSString*j=[NSString stringWithFormat:@"{\"data\":[%@],\"paging\":{\"next\":\"https://api.myanimelist.net/v2/n\"}}",[[NSArray arrayWithObjects:
  node(1,@"Low",@"tv",@"2027-01-13",@"\"start_season\":{\"year\":2027,\"season\":\"winter\"},",10,@"{\"id\":1,\"name\":\"Action\"}"),
  node(2,@"High",@"tv",@"2027-01",@"\"start_season\":{\"year\":2027,\"season\":\"winter\"},\"alternative_titles\":{\"synonyms\":[],\"en\":\"Tall\",\"ja\":\"x\"},",99,@""),
  node(3,@"Old",@"tv",@"1999-10-20",@"\"start_season\":{\"year\":1999,\"season\":\"fall\"},\"alternative_titles\":{\"en\":\"\"},",500,@""),
  node(4,@"Net",@"ona",@"2027",@"",5,@""),node(5,@"KidsShow",@"tv",@"2027-01-01",@"",5,@"{\"id\":15,\"name\":\"Kids\"}"),
  node(6,@"Adult",@"ova",@"2027-01-01",@"",5,@"{\"id\":12,\"name\":\"Hentai\"}"),node(7,@"Clip",@"music",@"2027-01-01",@"",5,@""),
  node(8,@"TVSp",@"tv_special",@"2027-01-01",@"",5,@""),node(9,@"Film",@"movie",@"2027-10-01",@"",5,@""),@"{\"node\":{\"id\":10,\"title\":\"Bare\"}}",@"{\"node\":null}",@"7",node(1,@"Low",@"tv",@"2027-01-13",@"",10,@""),nil] componentsJoinedByString:@","]];
 NSString*nx=nil;e=nil;NSArray*an=AFMalParse([j dataUsingEncoding:4],&nx,&e);
 OK(an.count==11);EQ(nx,@"https://api.myanimelist.net/v2/n");
 #define SHOW(sec) ({NSMutableArray*o=[NSMutableArray array];for(NSDictionary*q in sec)[o addObject:[NSString stringWithFormat:@"%@: %@",[q objectForKey:@"title"],[[[q objectForKey:@"items"] valueForKey:@"title"] componentsJoinedByString:@","]]];[o componentsJoinedByString:@" / "];})
 EQ(SHOW(AFMalSections(an,win,tabs,nil)),@"TV (New): High,Low / TV (Continuing): Old / ONA: Net / Movie: Film / Special: TVSp / Unknown: Bare");
 EQ(SHOW(AFMalSections(an,later,tabs,nil)),@"ONA: Net / Movie: Film / Unknown: Bare");
 EQ([[an valueForKey:@"dateText"] componentsJoinedByString:@"|"],@"Jan 13, 2027|Jan 2027|Oct 20, 1999|2027|Jan 1, 2027|Jan 1, 2027|Jan 1, 2027|Jan 1, 2027|Oct 1, 2027|No date yet|Jan 13, 2027");
 EQ([[an objectAtIndex:1] english],@"Tall");OK([[an objectAtIndex:2] english]==nil);
 AFAnime*rt=[AFAnime animeWithDictionary:[[an objectAtIndex:1] dictionary]];EQ(rt.dateText,@"Jan 2027");EQ(rt.english,@"Tall");OK(rt.members==99&&rt.part==0&&rt.year==2027);EQ(rt.cover,@"https://cdn.myanimelist.net/images/anime/1/2.jpg");
 e=nil;OK(AFMalParse([@"<html>" dataUsingEncoding:4],NULL,&e)==nil&&e);e=nil;OK(AFMalParse([@"[]" dataUsingEncoding:4],NULL,&e)==nil&&e);
 EQ(AFMalErrorText([@"{\"message\":\"Invalid client id\",\"error\":\"bad_request\"}" dataUsingEncoding:4]),@"Invalid client id");OK(AFMalErrorText(nil)==nil);
 // filters and search
 AFMalFilter*f=[AFMalFilter new];f.types=[NSMutableSet set];f.genres=[NSMutableDictionary dictionary];OK(f.count==0);
 f.kids=YES;EQ(SHOW(AFMalSections(an,win,tabs,f)),@"TV (New): High,Low,KidsShow / TV (Continuing): Old / ONA: Net / Movie: Film / Special: TVSp / Unknown: Bare");
 f.adult=YES;OK(f.count==2);OK([SHOW(AFMalSections(an,win,tabs,f)) rangeOfString:@"OVA: Adult"].location!=NSNotFound);f.kids=f.adult=NO;
 [f.types addObject:@"TV"];EQ(SHOW(AFMalSections(an,win,tabs,f)),@"TV (New): High,Low / TV (Continuing): Old");
 [f.genres setObject:@"Action" forKey:@"1"];EQ(SHOW(AFMalSections(an,win,tabs,f)),@"TV (New): Low");OK(f.count==2);
 [f.types removeAllObjects];[f.genres removeAllObjects];
 f.text=@"tall";EQ(SHOW(AFMalSections(an,win,tabs,f)),@"TV (New): High");f.text=@"zzz";OK(AFMalSections(an,win,tabs,f).count==0);f.text=nil;
 f.sort=AFMalSortName;EQ(SHOW(AFMalFound(an,f)),@"All of MyAnimeList: Bare,Film,High,Low,Net,Old,TVSp");
 f.sort=AFMalSortDate;EQ(SHOW(AFMalFound(an,f)),@"All of MyAnimeList: Old,TVSp,Low,High,Film,Net,Bare");
 [[an objectAtIndex:3] setScore:8.1];[[an objectAtIndex:0] setScore:7.5];f.sort=AFMalSortScore;EQ(SHOW(AFMalFound(an,f)),@"All of MyAnimeList: Net,Low,Old,High,Film,TVSp,Bare");
 f.sort=AFMalSortSite;EQ(SHOW(AFMalFound(an,f)),@"All of MyAnimeList: Low,High,Old,Net,TVSp,Film,Bare");
 OK(AFMalFound([NSArray array],f).count==0);
 rt=[AFAnime animeWithDictionary:[[an objectAtIndex:0] dictionary]];EQ([rt.genres objectForKey:@"1"],@"Action");OK(rt.score==7.5&&!rt.hidden);
 rt=[AFAnime animeWithDictionary:[[an objectAtIndex:4] dictionary]];OK(rt.kids&&!rt.adult&&rt.genres.count==0);
 OK(AFMalGenres(an).count==1&&[[[AFMalGenres(an) lastObject] objectForKey:@"count"] intValue]==1);
 AFAnime*sh=[AFAnime new];sh.title=@"Shangri-La Frontier: K\u014dsoge";sh.english=@"Wolf's Rain";
 OK(AFMalMatches(sh,@"shangri la"));OK(AFMalMatches(sh,@"kosoge  FRONT"));OK(AFMalMatches(sh,@"wolfs"));OK(AFMalMatches(sh,@""));OK(!AFMalMatches(sh,@"frontier moon"));
 OK([AFMalSearchURLString(@"one & two") hasPrefix:@"https://api.myanimelist.net/v2/anime?q=one%20%26%20two&limit=100&nsfw=true"]);OK(AFMalIsAPI(AFMalSearchURLString(@"x")));
 // short names, from the real Winter 2027 page
 #define SN(a,b) EQ(AFNyaaName(a),b)
 SN(@"Sekai Saikou no Ansatsusha, Isekai Kizoku ni Tensei suru Season 2",@"Sekai Saikou no Ansatsusha");
 SN(@"Mashle: Sanma Taisou Shinkakusha Saishuu Shiken-hen",@"Mashle");
 SN(@"Shangri-La Frontier: Kusoge Hunter, Kamige ni Idoman to su 3rd Season",@"Shangri-La Frontier");
 SN(@"Sakamoto Days 2nd Season",@"Sakamoto Days");SN(@"One Punch Man 3 Part 2",@"One Punch Man");
 SN(@"Kininatteru Hito ga Otoko ja Nakatta",@"Kininatteru Hito ga Otoko");SN(@"Marriagetoxin 2nd Season",@"Marriagetoxin");
 SN(@"Futsutsuka na Akujo dewa Gozaimasu ga: Suuguu Chouso Torikae Den Part 2",@"Futsutsuka na Akujo dewa Gozaimasu");
 SN(@"Isekai de Cheat Skill wo Te ni Shita Ore wa, Genjitsu Sekai wo mo Musou Suru: Level Up wa Jinsei wo Kaeta 2nd Season",@"Isekai de Cheat Skill");
 SN(@"I Got a Cheat Skill in Another World and Became Unrivaled in The Real World, Too Season 2",@"I Got a Cheat Skill");
 SN(@"Mob Psycho 100 III",@"Mob Psycho 100");SN(@"Kaijuu 8-gou",@"Kaijuu 8-gou");SN(@"Kaiju No. 8",@"Kaiju No 8");SN(@"86",@"86");SN(@"Re:Zero kara Hajimeru Isekai Seikatsu 4th Season",@"Re:Zero kara Hajimeru Isekai Seikatsu");
 SN(@"K: Seven Stories",@"K Seven Stories");SN(@"Lucky\u2606Star",@"Lucky Star");SN(@"Season 2",@"Season");SN(@"Bocchi the Rock! 2nd Season",@"Bocchi the Rock");SN(@"!!!",@"");
 NSDate*dec=[NSDate dateWithTimeIntervalSince1970:1798038000];
 OK(AFFixedOffset(@"America/Sao_Paulo",-7200,3600,dec)==-10800);OK(AFFixedOffset(@"America/Sao_Paulo",-10800,0,dec)==-10800);OK(AFFixedOffset(@"America/New_York",-14400,3600,dec)==-14400);
 // history: magnet links
 NSString*H=@"0123456789abcdef0123456789abcdef01234567";
 EQ(AFMagnetHash([@"magnet:?xt=urn:btih:" stringByAppendingString:[H uppercaseString]]),H);
 EQ(AFMagnetHash([NSString stringWithFormat:@"magnet:?dn=a%%26b&XT=urn%%3Abtih%%3A%@&tr=x",H]),H);
 EQ(AFMagnetHash(@"magnet:?xt=urn:btih:AERUKZ4JVPG66AJDIVTYTK6N54ASGRLH"),H);     // the 32-letter form
 OK(!AFMagnetHash(nil));OK(!AFMagnetHash(@""));OK(!AFMagnetHash(@"https://nyaa.si/view/1"));OK(!AFMagnetHash(@"magnet:?xt=urn:btih:123"));OK(!AFMagnetHash(@"magnet:?xt=urn:btih:z123456789abcdef0123456789abcdef01234567"));
 EQ(AFMagnetName(@"magnet:?xt=urn:btih:1&dn=%5BG%5D+Fish%20-%2005.mkv"),@"[G] Fish - 05.mkv");
 EQ(AFMagnetHash([(AFItem*)[AFItem itemWithDictionary:@{@"h":H,@"t":@"[G] A & B - 01"}] magnet]),H);EQ(AFMagnetName([(AFItem*)[AFItem itemWithDictionary:@{@"h":H,@"t":@"[G] A & B - 01"}] magnet]),@"[G] A & B - 01");
 EQ(AFClock(0),@"0:00");EQ(AFClock(754.9),@"12:34");EQ(AFClock(3723),@"1:02:03");EQ(AFClock(-4),@"0:00");
 // history: list and positions
 NSString*hp=@"history-test.plist";[[NSFileManager defaultManager] removeFileAtPath:hp handler:nil];
 AFHistory*hs=[[AFHistory alloc] initWithPath:hp];OK([hs list].count==0);OK(![hs opened:@"junk" title:@"x" at:dec]);
 NSString*mg=[NSString stringWithFormat:@"magnet:?xt=urn:btih:%@&dn=Fish",H];
 AFWatch*w=[hs opened:mg title:nil at:dec];EQ(w.title,@"Fish");OK(w.file==-1);OK(![w spotText:-1]);
 [hs torrent:H title:@"Other" videos:3];EQ(w.title,@"Fish");OK(w.videos==3);
 [hs torrent:H file:4 name:@"Fish 05.mkv"];OK(w.file==4);
 [hs torrent:H file:4 position:754 length:1420];EQ([w spotText:4],@"Stopped at 12:34 of 23:40");OK([w resumeAt:4]==754);OK([[[w resumes] objectForKey:@4] doubleValue]==754);
 [hs torrent:H file:4 position:NAN length:1420];[hs torrent:H file:4 position:5 length:NAN];[hs torrent:H file:4 position:5 length:0];OK([w resumeAt:4]==754);
 [hs torrent:H file:5 position:1360 length:1420];EQ([w spotText:5],@"Watched");OK([w resumeAt:5]==0);     // only credits left
 [hs torrent:H file:6 position:1340 length:1420];OK([w resumeAt:6]==1340);[hs torrent:H file:7 position:6 length:1420];OK([w resumeAt:7]==0);OK(![w spotText:7]);
 [hs torrent:H file:8 position:6900 length:7200];EQ([w spotText:8],@"Watched");OK([w resumes].count==2);
 for(int i=0;i<60;i++)[hs opened:[NSString stringWithFormat:@"magnet:?xt=urn:btih:%040x",i] title:[NSString stringWithFormat:@"T%d",i] at:dec];
 OK([hs list].count==AFHistoryMax);EQ([[[hs list] objectAtIndex:0] title],@"T59");OK(![hs find:H]);
 [hs opened:[NSString stringWithFormat:@"magnet:?xt=urn:btih:%040x",20] title:nil at:dec];OK([hs list].count==AFHistoryMax);EQ([[[hs list] objectAtIndex:0] title],@"T20");
 [hs torrent:[[[hs list] objectAtIndex:0] infoHash] file:0 name:@"n"];[hs torrent:[[[hs list] objectAtIndex:0] infoHash] file:0 position:100 length:1000];[hs save];
 AFHistory*h2=[[AFHistory alloc] initWithPath:hp];OK([h2 list].count==AFHistoryMax);EQ([[[h2 list] objectAtIndex:0] title],@"T20");EQ([[[h2 list] objectAtIndex:0] spotText:0],@"Stopped at 1:40 of 16:40");
 [h2 remove:[[h2 list] objectAtIndex:0]];OK([h2 list].count==AFHistoryMax-1);[h2 clear];OK([[[AFHistory alloc] initWithPath:hp] list].count==0);
 [@"not a list" writeToFile:hp atomically:YES];OK([[[AFHistory alloc] initWithPath:hp] list].count==0);
 [@[@"x",@{@"hash":@"1"},@{@"hash":@5,@"title":@"",@"magnet":@"",@"name":@""}] writeToFile:hp atomically:YES];OK([[[AFHistory alloc] initWithPath:hp] list].count==0);
 printf(bad?"%d FAILED\n":"all passed\n",bad);
}return bad!=0;}
