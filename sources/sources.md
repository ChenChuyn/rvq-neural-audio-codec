# Danh sách nguồn tài liệu đã kiểm chứng

Tài liệu tham khảo cho bài tập lớn: **"Mã hóa âm thanh bằng mạng neural sử dụng lượng tử hóa vector dư (Residual Vector Quantization – RVQ)"** (cài đặt lại bằng MATLAB). Toàn bộ 25 nguồn dưới đây đã được kiểm chứng về tác giả, năm công bố, nơi công bố, mã arXiv/DOI và liên kết công khai để phục vụ trích dẫn LaTeX và đưa vào NotebookLM.

> **Lưu ý kiểm chứng:** Mã `arXiv:2308.16052` trong danh sách gợi ý ban đầu thực tế thuộc một bài báo khác về giao tiếp hình ảnh (*Telepresence Lantern*, Weisswange et al., 2023). Mã arXiv chính xác của **SpeechTokenizer** đã được kiểm chứng và hiệu chỉnh là **`arXiv:2308.16692`**.

---

## 1. Codec âm thanh mạng neural dùng RVQ và kiến trúc nền tảng

1. **Zeghidour, N., Luebs, A., Omran, A., Skoglund, J., & Tagliasacchi, M. (2021/2022).** *SoundStream: An End-to-End Neural Audio Codec.* IEEE/ACM Transactions on Audio, Speech, and Language Processing, vol. 30, pp. 495–507 (arXiv preprint, July 2021).
   - **arXiv:** https://arxiv.org/abs/2107.03312
   - **PDF:** https://arxiv.org/pdf/2107.03312.pdf
   - **DOI:** https://doi.org/10.1109/TASLP.2021.3129994
   - **Mã nguồn chính thức:** Không công bố công khai (Google Research).
   - **Đóng góp chính:** Đề xuất codec âm thanh neural đầu-cuối đầu tiên kết hợp bộ mã hóa–giải mã tích chập SEANet với lượng tử hóa vector dư (RVQ) và huấn luyện đối kháng (waveform + STFT discriminator). Cơ chế *quantizer dropout* cho phép một mô hình duy nhất hoạt động linh hoạt trên dải bitrate 3–18 kbps ở 24 kHz.

2. **Défossez, A., Copet, J., Synnaeve, G., & Adi, Y. (2022/2023).** *High Fidelity Neural Audio Compression* (EnCodec). Transactions on Machine Learning Research (TMLR), 2023 (arXiv preprint, Oct. 2022).
   - **arXiv:** https://arxiv.org/abs/2210.13438
   - **PDF:** https://arxiv.org/pdf/2210.13438.pdf
   - **Mã nguồn chính thức:** https://github.com/facebookresearch/encodec
   - **Đóng góp chính:** Xây dựng codec âm thanh thời gian thực đa băng thông (1,5–24 kbps ở 24 kHz mono nhân quả và 3–24 kbps ở 48 kHz stereo) sử dụng kiến trúc SEANet kết hợp khối LSTM, bộ phân biệt đa thang MS-STFT và bộ cân bằng gradient loss balancer. Đề xuất thêm mô hình ngôn ngữ Transformer gọn nhẹ để mã hóa entropy các chỉ số RVQ, giúp giảm thêm bitrate mà không làm giảm chất lượng.

3. **Kumar, R., Seetharaman, P., Luebs, A., Kumar, I., & Kumar, K. (2023).** *High-Fidelity Audio Compression with Improved RVQGAN* (DAC – Descript Audio Codec). Advances in Neural Information Processing Systems 36 (NeurIPS 2023, Spotlight).
   - **arXiv:** https://arxiv.org/abs/2306.06546
   - **PDF:** https://arxiv.org/pdf/2306.06546.pdf
   - **Mã nguồn chính thức:** https://github.com/descriptinc/descript-audio-codec
   - **Đóng góp chính:** Khắc phục hiện tượng sụp đổ codebook (codebook collapse) bằng mã phân rã chiều thấp (factorized codes) kết hợp chuẩn hóa $L_2$, hàm kích hoạt tuần hoàn Snake, và hàm mất mát tái tạo đa thang mel-spectrogram kết hợp bộ phân biệt MPD và MRD. Đạt chất lượng tái tạo cao trên âm thanh phổ quát 44,1 kHz ở bitrate ~8 kbps (tỉ lệ nén ~90 lần).

4. **Tagliasacchi, M., Li, Y., de Chaumont Quitry, F., & Zeghidour, N. (2020).** *SEANet: A Multi-modal Speech Enhancement Network.* Proceedings of INTERSPEECH 2020.
   - **arXiv:** https://arxiv.org/abs/2009.02095
   - **PDF:** https://arxiv.org/pdf/2009.02095.pdf
   - **Đóng góp chính:** Giới thiệu kiến trúc mã hóa–giải mã tích chập 1D đối xứng hoàn toàn trên miền dạng sóng (wave-to-wave) với các khối tích chập giãn (dilated residual units) và giảm/tăng tần số lấy mẫu theo bước trượt (strided/transposed convolutions). Kiến trúc SEANet trở thành bộ khung encoder–decoder tiêu chuẩn cho SoundStream, EnCodec và nhiều codec neural thế hệ sau.

5. **van den Oord, A., Vinyals, O., & Kavukcuoglu, K. (2017).** *Neural Discrete Representation Learning* (VQ-VAE). Advances in Neural Information Processing Systems 30 (NeurIPS 2017).
   - **arXiv:** https://arxiv.org/abs/1711.00937
   - **PDF:** https://arxiv.org/pdf/1711.00937.pdf
   - **Đóng góp chính:** Đề xuất mô hình VQ-VAE học biểu diễn tiềm ẩn rời rạc bằng lượng tử hóa vector trong mạng neural sâu, tránh hiện tượng *posterior collapse* của VAE liên tục. Thiết lập công thức hàm mất mát codebook, commitment loss và cách truyền ngược gradient qua bộ lượng tử bằng straight-through estimator.

6. **Razavi, A., van den Oord, A., & Vinyals, O. (2019).** *Generating Diverse High-Fidelity Images with VQ-VAE-2.* Advances in Neural Information Processing Systems 32 (NeurIPS 2019).
   - **arXiv:** https://arxiv.org/abs/1906.00446
   - **PDF:** https://arxiv.org/pdf/1906.00446.pdf
   - **Đóng góp chính:** Mở rộng VQ-VAE sang cấu trúc phân cấp đa thang (thô-đến-tinh) và phổ biến hóa phương pháp cập nhật codebook bằng trung bình trượt hàm mũ (Exponential Moving Average – EMA) để ổn định quá trình học codebook thay cho cập nhật gradient trực tiếp.

---

## 2. Lý thuyết lượng tử hóa vector (VQ), thuật toán tối ưu và biến thể

7. **Lloyd, S. P. (1982).** *Least Squares Quantization in PCM.* IEEE Transactions on Information Theory, vol. 28, no. 2, pp. 129–137.
   - **DOI:** https://doi.org/10.1109/TIT.1982.1056489
   - **Đóng góp chính:** Thiết lập hai điều kiện cần tối ưu kinh điển cho bộ lượng tử hóa theo tiêu chí sai số bình phương trung bình (MSE): điều kiện láng giềng gần nhất và điều kiện trọng tâm, cùng thuật toán lặp Lloyd (tiền thân của k-means trong xử lý tín hiệu).

8. **Linde, Y., Buzo, A., & Gray, R. M. (1980).** *An Algorithm for Vector Quantizer Design* (Thuật toán LBG). IEEE Transactions on Communications, vol. 28, no. 1, pp. 84–95.
   - **DOI:** https://doi.org/10.1109/TCOM.1980.1094577
   - **Đóng góp chính:** Tổng quát hóa thuật toán Lloyd sang không gian đa chiều cho lượng tử hóa vector (VQ) trên tập dữ liệu huấn luyện thực nghiệm mà không cần biết trước phân bố xác suất giải tích, đồng thời đề xuất kỹ thuật khởi tạo tách từ mã (*splitting*).

9. **Gray, R. M. (1984).** *Vector Quantization.* IEEE ASSP Magazine, vol. 1, no. 2, pp. 4–29.
   - **DOI:** https://doi.org/10.1109/MASSP.1984.1162229
   - **Đóng góp chính:** Bài tổng quan nền tảng trình bày có hệ thống lý thuyết lượng tử hóa vector, phân hoạch Voronoi, quan hệ méo–tốc độ, và các cấu trúc VQ giảm độ phức tạp như tree-structured VQ và multistage VQ.

10. **Juang, B.-H., & Gray, A. H., Jr. (1982).** *Multiple Stage Vector Quantization for Speech Coding.* Proceedings of IEEE International Conference on Acoustics, Speech, and Signal Processing (ICASSP), vol. 7, pp. 597–600.
    - **DOI:** https://doi.org/10.1109/ICASSP.1982.1171604
    - **Đóng góp chính:** Đề xuất lượng tử hóa vector đa tầng (Multistage VQ – tiền thân trực tiếp của RVQ) cho mã hóa tiếng nói, giải quyết bài toán bùng nổ kích thước codebook và độ phức tạp tìm kiếm của VQ đơn tầng bằng cách lượng tử hóa tuần tự sai số dư.

11. **Gersho, A., & Gray, R. M. (1992).** *Vector Quantization and Signal Compression.* Kluwer Academic Publishers / Springer, Boston (ISBN: 978-0-7923-9181-4).
    - **DOI:** https://doi.org/10.1007/978-1-4615-3626-0
    - **Đóng góp chính:** Chuyên khảo kinh điển trình bày đầy đủ cơ sở toán học của lượng tử hóa vô hướng, lượng tử hóa vector, lý thuyết méo–tốc độ, quy tắc ~6 dB/bit cho PCM, cũng như các kiến trúc VQ có cấu trúc (residual/multistage VQ, product VQ, lattice VQ).

12. **Arthur, D., & Vassilvitskii, S. (2007).** *k-means++: The Advantages of Careful Seeding.* Proceedings of the 18th Annual ACM-SIAM Symposium on Discrete Algorithms (SODA '07), pp. 1027–1035.
    - **DOI:** https://doi.org/10.5555/1283383.1283494
    - **PDF (tác giả/Stanford):** https://theory.stanford.edu/~sergei/papers/kMeansPP-soda.pdf
    - **Đóng góp chính:** Đề xuất phương pháp khởi tạo tâm cụm ngẫu nhiên có trọng số theo bình phương khoảng cách $D(x)^2$ (k-means++), đảm bảo cận lý thuyết $O(\log K)$ so với nghiệm tối ưu toàn cục và cải thiện mạnh chất lượng hội tụ cũng như tốc độ của k-means/LBG.

13. **Jégou, H., Douze, M., & Schmid, C. (2011).** *Product Quantization for Nearest Neighbor Search.* IEEE Transactions on Pattern Analysis and Machine Intelligence (TPAMI), vol. 33, no. 1, pp. 117–128.
    - **DOI:** https://doi.org/10.1109/TPAMI.2010.57
    - **Đóng góp chính:** Hệ thống hóa lượng tử hóa tích (Product Quantization – PQ), phân tách không gian $D$ chiều thành $M$ không gian con trực giao lượng tử hóa độc lập, tạo cơ sở so sánh trực tiếp với RVQ về cách phân rã không gian và tính chất phân cấp thô-đến-tinh.

14. **Mentzer, F., Minnen, D., Agustsson, E., & Tschannen, M. (2024).** *Finite Scalar Quantization: VQ-VAE Made Simple* (FSQ). International Conference on Learning Representations (ICLR 2024).
    - **arXiv:** https://arxiv.org/abs/2309.15505
    - **PDF:** https://arxiv.org/pdf/2309.15505.pdf
    - **Đóng góp chính:** Đề xuất thay thế codebook VQ học được bằng lượng tử hóa vô hướng hữu hạn trên từng chiều của không gian chiếu thấp (làm tròn về lưới số nguyên cố định). FSQ loại bỏ hoàn toàn commitment loss, cập nhật EMA và hiện tượng sụp đổ codebook, đạt tỉ lệ sử dụng mã gần 100%.

---

## 3. Kỹ thuật huấn luyện, truyền ngược gradient và hàm mất mát âm thanh

15. **Bengio, Y., Léonard, N., & Courville, A. (2013).** *Estimating or Propagating Gradients Through Stochastic Neurons for Conditional Computation.* arXiv preprint.
    - **arXiv:** https://arxiv.org/abs/1308.3432
    - **PDF:** https://arxiv.org/pdf/1308.3432.pdf
    - **Đóng góp chính:** Chính thức hóa và phân tích bộ ước lượng truyền thẳng (*Straight-Through Estimator – STE*), cho phép sao chép gradient đi qua các phép toán rời rạc không khả vi trong lan truyền ngược; đây là nền tảng giúp huấn luyện đồng thời encoder và RVQ trong các codec neural.

16. **Yamamoto, R., Song, E., & Kim, J.-M. (2020).** *Parallel WaveGAN: A Fast Waveform Generation Model Based on Generative Adversarial Networks with Multi-Resolution Spectrogram.* Proceedings of IEEE ICASSP 2020, pp. 6199–6203.
    - **arXiv:** https://arxiv.org/abs/1910.11480
    - **PDF:** https://arxiv.org/pdf/1910.11480.pdf
    - **DOI:** https://doi.org/10.1109/ICASSP40776.2020.9053795
    - **Mã nguồn tham khảo (cộng đồng phổ biến):** https://github.com/kan-bayashi/ParallelWaveGAN
    - **Đóng góp chính:** Đề xuất hàm mất mát STFT đa độ phân giải (*Multi-Resolution STFT Loss*) kết hợp hội tụ phổ (spectral convergence) và biên độ log trên nhiều cỡ cửa sổ FFT, giúp cân bằng độ phân giải thời gian–tần số và ổn định quá trình tái tạo dạng sóng âm thanh.

17. **Kumar, K., Kumar, R., de Boissiere, T., Gestin, L., Teoh, W. Z., Sotelo, J., de Brébisson, A., Bengio, Y., & Courville, A. (2019).** *MelGAN: Generative Adversarial Networks for Conditional Waveform Synthesis.* Advances in Neural Information Processing Systems 32 (NeurIPS 2019).
    - **arXiv:** https://arxiv.org/abs/1910.06711
    - **PDF:** https://arxiv.org/pdf/1910.06711.pdf
    - **Mã nguồn chính thức:** https://github.com/descriptinc/melgan-neurips
    - **Đóng góp chính:** Giới thiệu bộ phân biệt đa thang trên miền thời gian (*Multi-Scale Discriminator – MSD*) và hàm mất mát khớp đặc trưng (*feature matching loss*), trở thành thành phần cốt lõi trong huấn luyện đối kháng của SoundStream và nhiều codec neural.

18. **Kong, J., Kim, J., & Bae, J. (2020).** *HiFi-GAN: Generative Adversarial Networks for Efficient and High Fidelity Speech Synthesis.* Advances in Neural Information Processing Systems 33 (NeurIPS 2020).
    - **arXiv:** https://arxiv.org/abs/2010.05646
    - **PDF:** https://arxiv.org/pdf/2010.05646.pdf
    - **Mã nguồn chính thức:** https://github.com/jik876/hifi-gan
    - **Đóng góp chính:** Đề xuất bộ phân biệt đa chu kỳ (*Multi-Period Discriminator – MPD*) và khối hợp nhất trường tiếp nhận đa nhánh (MRF), giúp nắm bắt cấu trúc tuần hoàn của tiếng nói và kết hợp hàm mất mát mel-spectrogram L1 — kỹ thuật được kế thừa trực tiếp trong DAC.

---

## 4. Đánh giá chất lượng, tập dữ liệu và codec truyền thống

19. **Chinen, M., Lim, F. S. C., Skoglund, J., Gureev, N., O'Gorman, F., & Hines, A. (2020).** *ViSQOL v3: An Open Source Production Ready Objective Speech and Audio Metric.* Proceedings of the 12th International Conference on Quality of Multimedia Experience (QoMEX 2020).
    - **arXiv:** https://arxiv.org/abs/2004.09584
    - **PDF:** https://arxiv.org/pdf/2004.09584.pdf
    - **DOI:** https://doi.org/10.1109/QoMEX48832.2020.9123150
    - **Mã nguồn chính thức:** https://github.com/google/visqol
    - **Đóng góp chính:** Cung cấp thước đo khách quan mã nguồn mở ước lượng chất lượng cảm nhận âm thanh/giọng nói theo thang MOS-LQO (1–5) dựa trên độ tương đồng phổ–thời gian NSIM, được sử dụng rộng rãi để đánh giá SoundStream, EnCodec và DAC.

20. **Panayotov, V., Chen, G., Povey, D., & Khudanpur, S. (2015).** *LibriSpeech: An ASR Corpus Based on Public Domain Audio Books.* Proceedings of IEEE ICASSP 2015, pp. 5206–5210.
    - **DOI:** https://doi.org/10.1109/ICASSP.2015.7178964
    - **Tập dữ liệu công khai:** https://www.openslr.org/12/
    - **Đóng góp chính:** Xây dựng bộ dữ liệu tiếng nói đọc sách nói tiếng Anh công khai khoảng 1000 giờ ở tần số lấy mẫu 16 kHz, được dùng làm bộ dữ liệu huấn luyện và kiểm thử chuẩn cho hầu hết các nghiên cứu mã hóa tiếng nói neural.

21. **Valin, J.-M., Vos, K., & Terriberry, T. B. (2012).** *Definition of the Opus Audio Codec.* Internet Engineering Task Force (IETF), RFC 6716, September 2012.
    - **DOI:** https://doi.org/10.17487/RFC6716
    - **Đặc tả công khai:** https://www.rfc-editor.org/rfc/rfc6716
    - **Đóng góp chính:** Chuẩn hóa codec âm thanh tương tác mã nguồn mở Opus, kết hợp bộ mã hóa tiếng nói dự báo tuyến tính SILK và bộ mã hóa miền tần số MDCT (CELT) trên dải bitrate 6–510 kbps; là mốc so sánh chuẩn mực nhất của codec truyền thống với các codec neural.

---

## 5. Ứng dụng token codec trong mô hình ngôn ngữ âm thanh và hướng phát triển

22. **Borsos, Z., Marinier, R., Vincent, D., Kharitonov, E., Pietquin, O., Sharifi, M., Roblek, D., Teboul, O., Grangier, D., Tagliasacchi, M., & Zeghidour, N. (2023).** *AudioLM: A Language Modeling Approach to Audio Generation.* IEEE/ACM Transactions on Audio, Speech, and Language Processing, vol. 31, pp. 2523–2533 (arXiv preprint, Sept. 2022).
    - **arXiv:** https://arxiv.org/abs/2209.03143
    - **PDF:** https://arxiv.org/pdf/2209.03143.pdf
    - **DOI:** https://doi.org/10.1109/TASLP.2023.3288409
    - **Đóng góp chính:** Minh họa sức mạnh của cấu trúc phân cấp thô-đến-tinh trong SoundStream RVQ bằng cách kết hợp token ngữ nghĩa (w2v-BERT) với token âm học thô và tinh của SoundStream để sinh tiếng nói và nhạc piano bằng mô hình ngôn ngữ hoàn toàn tự hồi quy.

23. **Wang, C., Chen, S., Wu, Y., Zhang, Z., Zhou, L., Liu, S., Chen, Z., Liu, Y., Wang, H., Li, J., He, L., Zhao, S., & Wei, F. (2023).** *Neural Codec Language Models are Zero-Shot Text to Speech Synthesizers* (VALL-E). arXiv preprint.
    - **arXiv:** https://arxiv.org/abs/2301.02111
    - **PDF:** https://arxiv.org/pdf/2301.02111.pdf
    - **Trang dự án / hệ sinh thái:** https://github.com/microsoft/unilm
    - **Đóng góp chính:** Khai thác chuỗi mã rời rạc 8 tầng RVQ từ EnCodec để chuyển bài toán tổng hợp tiếng nói (TTS) thành bài toán mô hình hóa ngôn ngữ có điều kiện, cho phép sao chép giọng nói không cần tinh chỉnh (*zero-shot*) chỉ từ 3 giây âm thanh mẫu.

24. **Zhang, X., Zhang, D., Li, S., Zhou, Y., & Qiu, X. (2024).** *SpeechTokenizer: Unified Speech Tokenizer for Speech Language Models.* International Conference on Learning Representations (ICLR 2024).
    - **arXiv:** https://arxiv.org/abs/2308.16692
    - **PDF:** https://arxiv.org/pdf/2308.16692.pdf
    - **Mã nguồn chính thức:** https://github.com/ZhangXInFD/SpeechTokenizer
    - **Đóng góp chính:** Tách bạch thông tin ngữ nghĩa và âm học ngay trong cấu trúc RVQ bằng cách chưng cất tri thức từ HuBERT vào tầng lượng tử đầu tiên ($m=1$), trong khi các tầng dư tiếp theo ($m=2,\dots,8$) chuyên mã hóa đặc trưng âm học và âm sắc người nói.

25. **Défossez, A., Mazaré, L., Orsini, M., Royer, A., Pérez, P., Jégou, H., Grave, E., & Zeghidour, N. (2024).** *Moshi: a speech-text foundation model for real-time dialogue* (giới thiệu codec **Mimi**). arXiv preprint (Kyutai).
    - **arXiv:** https://arxiv.org/abs/2410.00037
    - **PDF:** https://arxiv.org/pdf/2410.00037.pdf
    - **Mã nguồn chính thức:** https://github.com/kyutai-labs/moshi
    - **Đóng góp chính:** Giới thiệu mô hình đối thoại tiếng nói song công thời gian thực Moshi cùng codec streaming **Mimi** (24 kHz, tốc độ khung siêu thấp 12,5 Hz, 8 tầng RVQ với kích thước codebook 2048, bitrate 1,1 kbps), kết hợp chưng cất ngữ nghĩa từ WavLM vào tầng đầu tiên để phục vụ trực tiếp mô hình ngôn ngữ giọng nói độ trễ thấp.

## Bổ sung từ Perplexity (02/12/2026, Claude kiểm chứng)

Mã nguồn tham khảo (chỉ đọc để hiểu thuật toán; cài đặt MATLAB của đề tài viết mới):
- facebookresearch/encodec — mã chính thức EnCodec (MIT): https://github.com/facebookresearch/encodec
- descriptinc/descript-audio-codec — mã chính thức DAC (MIT): https://github.com/descriptinc/descript-audio-codec
- lucidrains/vector-quantize-pytorch — thư viện VQ/RVQ (EMA, thay mã chết, k-means init) (MIT): https://github.com/lucidrains/vector-quantize-pytorch
- wesbz/SoundStream — cài đặt SoundStream không chính thức (PyTorch): https://github.com/wesbz/SoundStream
- Trang ví dụ âm thanh SoundStream: https://google-research.github.io/seanet/soundstream/examples/

Ghi chú kiểm chứng:
- MathWorks không có ví dụ chính thức về VQ-VAE/codec RVQ (chỉ có LVQ phân loại và dlquantizer lượng tử hóa trọng số) → cài đặt RVQ trên MATLAB bằng vòng lặp huấn luyện tự viết (dlfeval/dlgradient) là cần thiết.
- Perplexity ghi quantizer dropout là của EnCodec: SAI. Kỹ thuật này do SoundStream đề xuất (arXiv:2107.03312); EnCodec dùng lại.
