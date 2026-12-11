# Kurulum Rehberi (TR): AWS + Google Cloud + Entra ID

Kodun tamamı hazır. Azure aboneliği gerekmiyor. Geriye **hesap girişleri** ve birkaç **tarayıcı işi** kalıyor.
Terminal komutlarını Claude Code içinde `!` ile başlatırsanız çıktı doğrudan konuşmaya düşer.

---

## Bölüm 1: Terminal girişleri

Claude Code'un komut satırına sırayla yazın:

```
! aws login
! gcloud auth login
! gcloud auth application-default login
! gh auth login
! az login --allow-no-subscriptions
```

| Komut | Ne yapar |
|---|---|
| `aws login` | AWS oturumunu yeniler (eski oturumun süresi dolmuştu). |
| `gcloud auth login` ve `gcloud auth application-default login` | Google (gmail) hesabınızla giriş yapar. İkinci komut Terraform'un kullanacağı kimliği oluşturur. |
| `gh auth login` | GitHub.com → HTTPS → "Login with a web browser". Ekrandaki kodu tarayıcıya girin. |
| `az login --allow-no-subscriptions` | Abonelik **istemeden** Entra dizininize giriş yapar. "No subscriptions found" uyarısı normaldir. Giriş başarılıysa kalıcı bir Entra dizininiz var demektir ve External ID deneme tenant'ına gerek kalmaz. Hata alırsanız Bölüm 2.1-B'ye geçin. |

---

## Bölüm 2: Tarayıcı işleri

### 2.1 Entra ID tenant'ı (iki yoldan biri)

**A) Kalıcı dizin varsa (önerilen):**
1. https://entra.microsoft.com adresine girin.
2. **Overview** sayfasından **Tenant ID**'yi alın.
3. **Roles & admins** altında hesabınızın **Global Administrator** olduğunu doğrulayın.

**B) Dizin yoksa: External ID ücretsiz deneme tenant'ı (kartsız, 30 gün):**
1. https://aka.ms/ciam-free-trial adresine gidin ve Microsoft hesabınızla girin.
2. Tenant oluşturulunca **Tenant ID**'yi ve **domain**'i (`<alt-alan>.onmicrosoft.com`) not edin. Alt alan adı (`<alt-alan>`) CI'da `ENTRA_EXTERNAL_SUBDOMAIN` olarak kullanılacak.
3. **External Identities → User flows → New user flow** adımında adı `signupsignin` verin ve kimlik sağlayıcı olarak **Email with password** seçin → **Create**.
   - Uygulamayı bu user flow'a bağlama adımı deploy'dan sonra (Bölüm 4).
4. ⚠️ Deneme tenant'ı 30 gün sonra silinir. Videoyu bu süre içinde çekin.

### 2.2 Firebase kullanım koşulları
1. https://console.firebase.google.com adresine aynı Google hesabıyla girin.
2. Kullanım koşulları (Terms) penceresi çıkarsa kabul edin. **Proje oluşturmayın**; projeyi Terraform oluşturacak.
3. Hiçbir aşamada **Blaze planına geçmeyin** ve kart eklemeyin. Proje ücretsiz Spark planında kalmalı.

### 2.3 Google Analytics 4 property'si
1. https://analytics.google.com → **Admin** → **Create** → **Property**.
2. Ayarlar: ad `Cloud Gallery`, saat dilimi Türkiye, para birimi USD.
3. **Web** data stream oluşturun. URL olarak şimdilik `example.com`, stream adı olarak `cloud-gallery-web` girin.
4. **Measurement ID**'yi (`G-XXXXXXXXXX`) kopyalayıp Claude'a verin. Bu değer gizli değildir.

---

## Bölüm 3: Tarayıcıdaki Claude için prompt

Aşağıdaki metni Chrome'daki Claude eklentisine yapıştırın:

```text
Bir üniversite bulut ödevi için hesap ayarlarını yapmama yardım et. Her adımda ekranda ne gördüğünü bana kısaca söyle. Hiçbir yerde ödeme bilgisi girme, plan yükseltme (ör. Firebase Blaze) yapma, bir şey satın alma ve var olan bir kaynağı silme. Ödeme, kart ya da yükseltme isteyen bir ekran çıkarsa dur ve bana sor. Oturum açık değilse bana söyle ve benim giriş yapmamı bekle.

GÖREV 1: Microsoft Entra ID dizini
1. https://entra.microsoft.com adresine git.
2. Bir dizine girebiliyorsan Overview sayfasındaki "Tenant ID", "Primary domain" ve tenant türünü (Workforce ya da External) not et. "Roles & admins" altında oturumdaki kullanıcının "Global Administrator" olup olmadığını kontrol et. Hesabın birden fazla dizini varsa (sağ üst > Switch directory) hepsini listele.
3. Hiç dizin yoksa ya da giriş başarısız olursa https://aka.ms/ciam-free-trial adresine git ve ücretsiz External ID deneme tenant'ı oluştur (kart istenmemeli; isterse dur). Ardından tenant'ın Tenant ID'sini ve domain'ini (xxx.onmicrosoft.com) not et. Sonra External Identities > User flows > New user flow adımında adı "signupsignin" olan, "Email with password" kullanan bir sign-up/sign-in akışı oluştur.

GÖREV 2: Firebase koşulları
1. https://console.firebase.google.com adresine git.
2. Kullanım koşulları (terms) penceresi çıkarsa kabul et. PROJE OLUŞTURMA.

GÖREV 3: Google Analytics 4
1. https://analytics.google.com adresine git.
2. Admin > Create > Property adımında: ad "Cloud Gallery", saat dilimi "Turkey", para birimi "US Dollar". İş bilgilerinde küçük işletmeyi ve varsayılanları seç. Hesap gerekiyorsa hesap adını "Cloud Homework" yap.
3. "Web" data stream oluştur: URL "example.com", stream adı "cloud-gallery-web".
4. Measurement ID'yi (G- ile başlar) not et.

SONUÇ: Bana şu formatta bir özet ver:
- Entra tenant türü (Workforce / External ID deneme):
- Entra Tenant ID:
- Entra domain (xxx.onmicrosoft.com):
- Global Administrator mıyım: evet/hayır
- (External ise) user flow "signupsignin" oluşturuldu mu: evet/hayır
- Firebase koşulları kabul edildi mi: evet/hayır
- GA4 Measurement ID:
```

Claude'un verdiği özeti Claude Code'a yapıştırın. Ayrıca şunları yazın:
- **bütçe alarmı e-postası** (yalnızca yerel `terraform.tfvars` dosyasına yazılır, repoya girmez)
- **repo public mi, private mi** olacak

---

## Bölüm 4: Deploy sonrası tarayıcı işleri (videodan önce)

1. **Yalnızca External ID kullanıyorsanız:** Entra admin center → External Identities → User flows → `signupsignin` → **Applications** → **Add application** → `photogallery-spa` seçin. Bu adım olmadan giriş ekranında kayıt seçeneği çıkmaz.
2. **GA4 stream URL'si:** Admin → Data streams → `cloud-gallery-web` adımında URL'yi Firebase Hosting adresiyle (`https://<proje-id>.web.app`) değiştirin.
3. **Uygulamayı deneyin:** Siteye girin, Microsoft ile oturum açın (External ID'de "Sign up" ile kendinize bir kullanıcı oluşturun) ve fotoğraf yükleyin. Birkaç saniye içinde küçük resim görünmeli.
4. **GA4 Realtime:** Reports → Realtime ekranında `upload_photo` olayını görün. Bu ekran videoda gösterilecek. İsterseniz Admin → Events altında `upload_photo` için **Mark as key event** seçeneğini açın.
5. **Maliyet ekran görüntüleri:**
   - AWS: Billing and Cost Management → **Bills** (ya da Cost Explorer) → `docs/cost-aws.png`
   - Google Cloud: https://console.cloud.google.com/billing sayfasında projeye bağlı faturalandırma hesabı olmadığını gösteren ekran, ya da Firebase Console → **Usage and billing** (Spark planı, $0) → `docs/cost-gcp.png`
6. **Video:** En fazla 10 dakika. Akış: 1 dk fikir ve mimari, 4 dk uygulama, 4 dk Terraform, pipeline ve Secrets Manager, 1 dk maliyet. YouTube'a **Unlisted** olarak yükleyip linki README'ye ekleyin.
7. **Kapatma:** Videodan sonra GitHub → Actions → **Destroy** → Run workflow → `destroy` yazın.

### Video öncesi kontrol prompt'u (isteğe bağlı)

```text
Açık sekmelerde şu kontrolleri yap ve sonucu bana bildir. Hiçbir şeyi silme ya da değiştirme, gizli değerleri ekranda açma:
1. AWS Console > Billing and Cost Management > Bills: bu ayın toplamını söyle.
2. AWS Console > Secrets Manager: "photogallery/gcp-firestore-key" var mı? (değeri gösterme)
3. AWS Console > Lambda: "photogallery-api" ve "photogallery-thumbnail" fonksiyonları var mı? thumbnail fonksiyonunun tetikleyicisi S3 mü?
4. Firebase Console > projem > Firestore Database: "users" koleksiyonu altında kayıt var mı?
5. Firebase Console > Usage and billing: plan Spark mı?
6. Google Analytics > Reports > Realtime: son 30 dakikada "upload_photo" olayı var mı?
```
