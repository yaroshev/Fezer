SET session_replication_role = replica;

--
-- PostgreSQL database dump
--

-- Dumped from database version 15.8
-- Dumped by pg_dump version 15.8

SET statement_timeout = 0;
SET lock_timeout = 0;
SET idle_in_transaction_session_timeout = 0;
SET client_encoding = 'UTF8';
SET standard_conforming_strings = on;
SELECT pg_catalog.set_config('search_path', '', false);
SET check_function_bodies = false;
SET xmloption = content;
SET client_min_messages = warning;
SET row_security = off;

--
-- Data for Name: users; Type: TABLE DATA; Schema: api; Owner: postgres
--

INSERT INTO "api"."users" ("id", "email", "role", "first_name", "last_name", "is_active", "created_at", "updated_at", "phone_number", "avatar_url", "date_of_birth", "bio", "department", "position", "company_name", "start_date") VALUES
	('1e43958d-81c2-4468-b567-650b208fccb5', 'employee@mfc.com', 'employee', NULL, NULL, true, '2025-06-06 19:26:34.130253+00', '2025-06-06 19:26:34.130253+00', '[]', NULL, NULL, NULL, NULL, NULL, NULL, NULL),
	('7316dafb-c17e-4ac1-b325-ca417a991387', 'che-ann@madnessinc.ca', 'admin', 'Che-Ann', 'Cadiz', true, '2025-06-19 21:11:28+00', '2025-06-19 21:11:28+00', '[]', NULL, NULL, NULL, NULL, NULL, NULL, NULL),
	('494b11ad-b609-4fa3-b942-bca25ff45763', 'dimitri@madnessinc.ca', 'admin', 'Dimitri', 'Tsonev', true, '2025-06-20 01:56:39+00', '2025-06-20 01:56:39+00', '[]', NULL, NULL, NULL, NULL, NULL, NULL, NULL),
	('fbfa613a-a5b7-4b5c-bdbc-5fe3fe5acbb5', 'jordan@madnessinc.ca', 'admin', 'Jordan', 'Moyah', true, '2025-06-20 19:08:26+00', '2025-06-20 19:08:26+00', '[]', NULL, NULL, NULL, NULL, NULL, NULL, NULL),
	('ef4cf875-06a7-4851-baf3-31db18de2ce4', 'sebas.tian.ramos@outlook.com', 'employee', 'Sebastian', 'Ramos', true, '2025-06-23 13:15:22+00', '2025-06-23 13:15:22+00', '[]', NULL, NULL, NULL, NULL, NULL, NULL, NULL),
	('7a912f31-3979-492b-b1d6-b32e78507721', 'formwork666@gmail.com', 'employee', 'Bruno', 'Belzile', true, '2025-06-23 14:15:52+00', '2025-06-23 14:15:52+00', '[]', NULL, NULL, NULL, NULL, NULL, NULL, NULL),
	('227a70ad-7bc2-476e-9487-a7e84692a92b', 'admin@mfc.com', 'admin', NULL, NULL, true, '2025-06-06 19:26:34.130253+00', '2025-06-30 18:04:39+00', '[]', '227A70AD-7BC2-476E-9487-A7E84692A92B/avatar.jpg', NULL, NULL, NULL, NULL, NULL, NULL),
	('dcf50a40-8f54-4b12-a81c-65409d13e086', 'yaroslav.to.hn@gmail.com', 'client', 'Yaroslav', 'Shevchenko', true, '2025-06-30 19:53:26+00', '2025-06-30 19:56:01+00', '[]', NULL, NULL, NULL, NULL, NULL, NULL, NULL),
	('70892ad0-bb45-4946-a0cf-eea6e504c6c1', 'yaroshev@icloud.com', 'admin', 'Yaroslav', 'Shevchenko', true, '2025-06-19 06:00:13+00', '2025-07-05 05:00:37+00', '2508808401', '70892AD0-BB45-4946-A0CF-EEA6E504C6C1/avatar.jpg', '1995-05-25', 'Building day in and day out ', 'Office', 'Marketing & Innovations', 'Madness Forming Construction', '2025-02-03');


--
-- Data for Name: access_requests; Type: TABLE DATA; Schema: api; Owner: postgres
--

INSERT INTO "api"."access_requests" ("id", "first_name", "last_name", "email", "requested_role", "status", "message", "created_at", "reviewed_at", "reviewed_by", "admin_notes", "phone_number") VALUES
	('518aa080-d73c-4d40-8503-801d9ad8bbb9', 'Yaroslav', 'Shevchenko', 'yaroshev@icloud.com', 'employee', 'approved', 'I got hired by Dimitri over the phone call', '2025-06-19 05:59:49+00', '2025-06-19 06:00:13+00', '227a70ad-7bc2-476e-9487-a7e84692a92b', NULL, '2508808401'),
	('b3407c67-eb4e-45dc-9b9f-747cbddf82b9', 'Che-Ann', 'Cadiz', 'che-ann@madnessinc.ca', 'client', 'approved', 'This is Shay', '2025-06-19 21:10:12+00', '2025-06-19 21:11:28+00', '227a70ad-7bc2-476e-9487-a7e84692a92b', NULL, '6047109079'),
	('eff49bee-62ec-4cb9-ab04-3df28362d4fb', 'Dimitri', 'Tsonev', 'dimitri@madnessinc.ca', 'admin', 'approved', 'Hello I’m Dimitri, owner of madness forming construction', '2025-06-19 23:45:30+00', '2025-06-20 01:56:40+00', '227a70ad-7bc2-476e-9487-a7e84692a92b', NULL, '+1 (604) 440-0362'),
	('ae5b2a89-9d50-4d82-b58e-6e5c90bd751a', 'Jordan', 'Moyah', 'jordan@madnessinc.ca', 'admin', 'approved', 'Trial run', '2025-06-20 18:57:52+00', '2025-06-20 19:08:26+00', '70892ad0-bb45-4946-a0cf-eea6e504c6c1', NULL, '(604) 910-3329'),
	('278d0da8-b5bd-4c8f-b2c8-ce5d65ef31be', 'Example', '2', 'example2@example.com', 'client', 'denied', 'Example 2', '2025-06-20 20:30:03+00', '2025-06-20 22:05:40+00', '227a70ad-7bc2-476e-9487-a7e84692a92b', NULL, '2502502503'),
	('f6e304ff-a63b-4574-a879-d47c98ccbe9b', 'Example', '3', 'example3@example.com', 'client', 'denied', 'Example 3', '2025-06-20 20:30:33+00', '2025-06-20 22:05:42+00', '227a70ad-7bc2-476e-9487-a7e84692a92b', NULL, '2502502504'),
	('27e5e58b-18de-4aa3-b632-cafe9241e891', 'Example', '1', 'example1@example.com', 'client', 'denied', 'Example', '2025-06-20 20:29:29+00', '2025-06-20 22:05:35+00', '227a70ad-7bc2-476e-9487-a7e84692a92b', NULL, '2502502502'),
	('5569e5c6-69e7-400d-8422-aa776ca9c6a1', 'Sebastian', 'Ramos', 'sebas.tian.ramos@outlook.com', 'employee', 'approved', 'Constance house', '2025-06-23 02:12:41+00', '2025-06-23 13:15:22+00', '227a70ad-7bc2-476e-9487-a7e84692a92b', NULL, '7785126906'),
	('1c66f4ff-cf13-4f35-8513-978087812c0b', 'Bruno', 'Belzile', 'formwork666@gmail.com', 'employee', 'approved', 'Here it comes', '2025-06-23 14:15:09+00', '2025-06-23 14:15:57+00', '227a70ad-7bc2-476e-9487-a7e84692a92b', NULL, '+17785353666');


--
-- Data for Name: projects; Type: TABLE DATA; Schema: api; Owner: postgres
--

INSERT INTO "api"."projects" ("id", "name", "description", "location", "is_active", "created_at", "assigned_manager_id") VALUES
	('c29f90c4-7009-489c-84b3-8f612094021a', 'Constance House', 'Small multi unit building', '42 Constance', true, '2025-05-27 01:51:32+00', NULL),
	('58998924-13bc-4c84-8226-d52d9476a8f1', 'Test Project', 'Inserted via SQL', 'Vancouver, BC', false, '2025-05-24 02:30:00+00', NULL),
	('a4886469-cd64-4b3a-926f-de692af65897', 'Ovis', 'Multi story', '3200 Tillicum Rd, Victoria', true, '2025-05-25 16:08:19+00', NULL);


--
-- Data for Name: attendance; Type: TABLE DATA; Schema: api; Owner: postgres
--

INSERT INTO "api"."attendance" ("id", "user_id", "clock_in", "clock_out", "photo_url", "location", "created_at", "project_id", "is_equipped", "notes", "work_photos", "clock_out_photo_url") VALUES
	('a8cb68f0-53d0-4309-9f06-90f6ed355a39', '1e43958d-81c2-4468-b567-650b208fccb5', '2025-05-25 21:40:20', '2025-05-25 21:41:06', 'https://bpnwodgubpmhhkpoygip.supabase.co/storage/v1/object/public/photos/attendance/A8CB68F0-53D0-4309-9F06-90F6ED355A39/clock_in_selfie.jpg', NULL, '2025-05-25 21:40:21', 'a4886469-cd64-4b3a-926f-de692af65897', true, 'Taking notes ', '{https://bpnwodgubpmhhkpoygip.supabase.co/storage/v1/object/public/photos/attendance/A8CB68F0-53D0-4309-9F06-90F6ED355A39/work_photo_0.jpg,https://bpnwodgubpmhhkpoygip.supabase.co/storage/v1/object/public/photos/attendance/A8CB68F0-53D0-4309-9F06-90F6ED355A39/work_photo_1.jpg}', 'https://bpnwodgubpmhhkpoygip.supabase.co/storage/v1/object/public/photos/attendance/A8CB68F0-53D0-4309-9F06-90F6ED355A39/clock_out_selfie.jpg'),
	('35e2753f-c7b5-4719-a340-8a29da079ce8', '227a70ad-7bc2-476e-9487-a7e84692a92b', '2025-05-25 19:25:02', '2025-05-25 19:28:15', 'https://bpnwodgubpmhhkpoygip.supabase.co/storage/v1/object/public/photos/attendance/35E2753F-C7B5-4719-A340-8A29DA079CE8/clock_in_selfie.jpg', NULL, '2025-05-25 19:25:03', '58998924-13bc-4c84-8226-d52d9476a8f1', true, 'Notes', '{https://bpnwodgubpmhhkpoygip.supabase.co/storage/v1/object/public/photos/attendance/35E2753F-C7B5-4719-A340-8A29DA079CE8/work_photo_0.jpg}', 'https://bpnwodgubpmhhkpoygip.supabase.co/storage/v1/object/public/photos/attendance/35E2753F-C7B5-4719-A340-8A29DA079CE8/clock_out_selfie.jpg'),
	('ed41565d-de25-4937-a7b9-ff50fe6c23e5', '227a70ad-7bc2-476e-9487-a7e84692a92b', '2025-05-25 19:37:44', '2025-05-25 19:38:47', 'https://bpnwodgubpmhhkpoygip.supabase.co/storage/v1/object/public/photos/attendance/ED41565D-DE25-4937-A7B9-FF50FE6C23E5/clock_in_selfie.jpg', NULL, '2025-05-25 19:37:45', 'a4886469-cd64-4b3a-926f-de692af65897', true, 'Taking notes here', '{https://bpnwodgubpmhhkpoygip.supabase.co/storage/v1/object/public/photos/attendance/ED41565D-DE25-4937-A7B9-FF50FE6C23E5/work_photo_0.jpg,https://bpnwodgubpmhhkpoygip.supabase.co/storage/v1/object/public/photos/attendance/ED41565D-DE25-4937-A7B9-FF50FE6C23E5/work_photo_1.jpg,https://bpnwodgubpmhhkpoygip.supabase.co/storage/v1/object/public/photos/attendance/ED41565D-DE25-4937-A7B9-FF50FE6C23E5/work_photo_2.jpg,https://bpnwodgubpmhhkpoygip.supabase.co/storage/v1/object/public/photos/attendance/ED41565D-DE25-4937-A7B9-FF50FE6C23E5/work_photo_3.jpg}', 'https://bpnwodgubpmhhkpoygip.supabase.co/storage/v1/object/public/photos/attendance/ED41565D-DE25-4937-A7B9-FF50FE6C23E5/clock_out_selfie.jpg'),
	('582f8865-84ea-445a-ac66-89d921ef1947', '227a70ad-7bc2-476e-9487-a7e84692a92b', '2025-05-25 19:52:27', '2025-05-25 19:53:07', 'https://bpnwodgubpmhhkpoygip.supabase.co/storage/v1/object/public/photos/attendance/582F8865-84EA-445A-AC66-89D921EF1947/clock_in_selfie.jpg', NULL, '2025-05-25 19:52:28', 'a4886469-cd64-4b3a-926f-de692af65897', true, 'Here’s another one ', '{https://bpnwodgubpmhhkpoygip.supabase.co/storage/v1/object/public/photos/attendance/582F8865-84EA-445A-AC66-89D921EF1947/work_photo_0.jpg,https://bpnwodgubpmhhkpoygip.supabase.co/storage/v1/object/public/photos/attendance/582F8865-84EA-445A-AC66-89D921EF1947/work_photo_1.jpg}', 'https://bpnwodgubpmhhkpoygip.supabase.co/storage/v1/object/public/photos/attendance/582F8865-84EA-445A-AC66-89D921EF1947/clock_out_selfie.jpg'),
	('87491786-3ec2-465e-9298-249ac230eee6', '1e43958d-81c2-4468-b567-650b208fccb5', '2025-05-25 20:07:11', '2025-05-25 20:08:52', 'https://bpnwodgubpmhhkpoygip.supabase.co/storage/v1/object/public/photos/attendance/87491786-3EC2-465E-9298-249AC230EEE6/clock_in_selfie.jpg', NULL, '2025-05-25 20:07:13', 'a4886469-cd64-4b3a-926f-de692af65897', true, 'That was fucking awesome ', '{https://bpnwodgubpmhhkpoygip.supabase.co/storage/v1/object/public/photos/attendance/87491786-3EC2-465E-9298-249AC230EEE6/work_photo_0.jpg,https://bpnwodgubpmhhkpoygip.supabase.co/storage/v1/object/public/photos/attendance/87491786-3EC2-465E-9298-249AC230EEE6/work_photo_1.jpg,https://bpnwodgubpmhhkpoygip.supabase.co/storage/v1/object/public/photos/attendance/87491786-3EC2-465E-9298-249AC230EEE6/work_photo_2.jpg,https://bpnwodgubpmhhkpoygip.supabase.co/storage/v1/object/public/photos/attendance/87491786-3EC2-465E-9298-249AC230EEE6/work_photo_3.jpg}', 'https://bpnwodgubpmhhkpoygip.supabase.co/storage/v1/object/public/photos/attendance/87491786-3EC2-465E-9298-249AC230EEE6/clock_out_selfie.jpg'),
	('3d015aeb-c0cd-4af1-a316-720419de6f37', '1e43958d-81c2-4468-b567-650b208fccb5', '2025-05-26 17:27:26', '2025-05-26 17:28:55', 'https://bpnwodgubpmhhkpoygip.supabase.co/storage/v1/object/public/photos/attendance/3D015AEB-C0CD-4AF1-A316-720419DE6F37/clock_in_selfie.jpg', NULL, '2025-05-26 17:27:27', 'a4886469-cd64-4b3a-926f-de692af65897', true, 'Notes', '{https://bpnwodgubpmhhkpoygip.supabase.co/storage/v1/object/public/photos/attendance/3D015AEB-C0CD-4AF1-A316-720419DE6F37/work_photo_0.jpg}', 'https://bpnwodgubpmhhkpoygip.supabase.co/storage/v1/object/public/photos/attendance/3D015AEB-C0CD-4AF1-A316-720419DE6F37/clock_out_selfie.jpg'),
	('b0bf23fb-7574-4d6a-8fe0-dd988a3ecd9c', '1e43958d-81c2-4468-b567-650b208fccb5', '2025-05-26 18:41:58', '2025-05-26 18:42:09', 'https://bpnwodgubpmhhkpoygip.supabase.co/storage/v1/object/public/photos/attendance/B0BF23FB-7574-4D6A-8FE0-DD988A3ECD9C/clock_in_selfie.jpg', NULL, '2025-05-26 18:41:58', 'a4886469-cd64-4b3a-926f-de692af65897', true, NULL, NULL, 'https://bpnwodgubpmhhkpoygip.supabase.co/storage/v1/object/public/photos/attendance/B0BF23FB-7574-4D6A-8FE0-DD988A3ECD9C/clock_out_selfie.jpg'),
	('a01f83cd-d54a-4d60-9d95-476a72dfbbdf', '227a70ad-7bc2-476e-9487-a7e84692a92b', '2025-05-26 19:47:57', '2025-05-26 19:48:22', 'https://bpnwodgubpmhhkpoygip.supabase.co/storage/v1/object/public/photos/attendance/A01F83CD-D54A-4D60-9D95-476A72DFBBDF/clock_in_selfie.jpg', NULL, '2025-05-26 19:47:58', 'a4886469-cd64-4b3a-926f-de692af65897', true, NULL, NULL, 'https://bpnwodgubpmhhkpoygip.supabase.co/storage/v1/object/public/photos/attendance/A01F83CD-D54A-4D60-9D95-476A72DFBBDF/clock_out_selfie.jpg'),
	('fdafd92d-20c6-4639-9a6e-b9ba2a9592c4', '1e43958d-81c2-4468-b567-650b208fccb5', '2025-05-27 03:03:29', '2025-05-27 03:03:56', 'https://bpnwodgubpmhhkpoygip.supabase.co/storage/v1/object/public/photos/attendance/FDAFD92D-20C6-4639-9A6E-B9BA2A9592C4/clock_in_selfie.jpg', NULL, '2025-05-27 03:03:30', 'c29f90c4-7009-489c-84b3-8f612094021a', true, NULL, NULL, 'https://bpnwodgubpmhhkpoygip.supabase.co/storage/v1/object/public/photos/attendance/FDAFD92D-20C6-4639-9A6E-B9BA2A9592C4/clock_out_selfie.jpg'),
	('f9cfa19f-4c1b-4be2-a7fa-2e06466bbbb4', '1e43958d-81c2-4468-b567-650b208fccb5', '2025-05-28 13:39:33', '2025-05-28 21:21:27', 'https://bpnwodgubpmhhkpoygip.supabase.co/storage/v1/object/public/photos/attendance/F9CFA19F-4C1B-4BE2-A7FA-2E06466BBBB4/clock_in_selfie.jpg', NULL, '2025-05-28 13:39:33', 'a4886469-cd64-4b3a-926f-de692af65897', true, NULL, NULL, 'https://bpnwodgubpmhhkpoygip.supabase.co/storage/v1/object/public/photos/attendance/F9CFA19F-4C1B-4BE2-A7FA-2E06466BBBB4/clock_out_selfie.jpg'),
	('d9a2725b-9f46-451f-b761-32bbf56191e7', '1e43958d-81c2-4468-b567-650b208fccb5', '2025-05-29 00:37:53', '2025-05-29 01:07:02', 'https://bpnwodgubpmhhkpoygip.supabase.co/storage/v1/object/public/photos/attendance/D9A2725B-9F46-451F-B761-32BBF56191E7/clock_in_selfie.jpg', NULL, '2025-05-29 00:37:54', 'c29f90c4-7009-489c-84b3-8f612094021a', true, NULL, NULL, 'https://bpnwodgubpmhhkpoygip.supabase.co/storage/v1/object/public/photos/attendance/D9A2725B-9F46-451F-B761-32BBF56191E7/clock_out_selfie.jpg'),
	('ab716d9c-a772-4464-93d4-7a698a18bd02', '227a70ad-7bc2-476e-9487-a7e84692a92b', '2025-05-30 18:15:53', '2025-05-30 18:22:23', 'https://bpnwodgubpmhhkpoygip.supabase.co/storage/v1/object/public/photos/attendance/AB716D9C-A772-4464-93D4-7A698A18BD02/clock_in_selfie.jpg', NULL, '2025-05-30 18:15:54', 'a4886469-cd64-4b3a-926f-de692af65897', true, 'Notes', '{https://bpnwodgubpmhhkpoygip.supabase.co/storage/v1/object/public/photos/attendance/AB716D9C-A772-4464-93D4-7A698A18BD02/work_photo_0.jpg,https://bpnwodgubpmhhkpoygip.supabase.co/storage/v1/object/public/photos/attendance/AB716D9C-A772-4464-93D4-7A698A18BD02/work_photo_1.jpg}', 'https://bpnwodgubpmhhkpoygip.supabase.co/storage/v1/object/public/photos/attendance/AB716D9C-A772-4464-93D4-7A698A18BD02/clock_out_selfie.jpg'),
	('f0c16bb5-a390-43d4-a86a-e4a7ca6371f1', '1e43958d-81c2-4468-b567-650b208fccb5', '2025-05-30 18:25:09', '2025-05-30 18:27:11', 'https://bpnwodgubpmhhkpoygip.supabase.co/storage/v1/object/public/photos/attendance/F0C16BB5-A390-43D4-A86A-E4A7CA6371F1/clock_in_selfie.jpg', NULL, '2025-05-30 18:25:10', 'c29f90c4-7009-489c-84b3-8f612094021a', true, NULL, NULL, 'https://bpnwodgubpmhhkpoygip.supabase.co/storage/v1/object/public/photos/attendance/F0C16BB5-A390-43D4-A86A-E4A7CA6371F1/clock_out_selfie.jpg'),
	('9922598f-44c7-4bb3-a92f-513fc727089c', '227a70ad-7bc2-476e-9487-a7e84692a92b', '2025-06-10 14:27:48', '2025-06-10 14:29:16', 'https://bpnwodgubpmhhkpoygip.supabase.co/storage/v1/object/public/photos/attendance/9922598F-44C7-4BB3-A92F-513FC727089C/clock_in_selfie.jpg', NULL, '2025-06-10 14:27:49', 'a4886469-cd64-4b3a-926f-de692af65897', true, NULL, NULL, 'https://bpnwodgubpmhhkpoygip.supabase.co/storage/v1/object/public/photos/attendance/9922598F-44C7-4BB3-A92F-513FC727089C/clock_out_selfie.jpg'),
	('4abafdfb-6028-4d65-a295-6a9cfc52da7d', '227a70ad-7bc2-476e-9487-a7e84692a92b', '2025-06-20 00:33:08', '2025-06-20 01:52:53', 'https://bpnwodgubpmhhkpoygip.supabase.co/storage/v1/object/public/photos/attendance/4ABAFDFB-6028-4D65-A295-6A9CFC52DA7D/clock_in_selfie.jpg', NULL, '2025-06-20 00:33:09', 'a4886469-cd64-4b3a-926f-de692af65897', true, NULL, NULL, 'https://bpnwodgubpmhhkpoygip.supabase.co/storage/v1/object/public/photos/attendance/4ABAFDFB-6028-4D65-A295-6A9CFC52DA7D/clock_out_selfie.jpg'),
	('948dad92-c2c9-4307-99df-91381437c728', '1e43958d-81c2-4468-b567-650b208fccb5', '2025-06-20 00:55:33', '2025-06-20 19:17:09', 'https://bpnwodgubpmhhkpoygip.supabase.co/storage/v1/object/public/photos/attendance/948DAD92-C2C9-4307-99DF-91381437C728/clock_in_selfie.jpg', NULL, '2025-06-20 00:55:34', 'a4886469-cd64-4b3a-926f-de692af65897', true, 'Yeahaw ', '{https://bpnwodgubpmhhkpoygip.supabase.co/storage/v1/object/public/photos/attendance/948DAD92-C2C9-4307-99DF-91381437C728/work_photo_0.jpg}', 'https://bpnwodgubpmhhkpoygip.supabase.co/storage/v1/object/public/photos/attendance/948DAD92-C2C9-4307-99DF-91381437C728/clock_out_selfie.jpg'),
	('a4651396-e58a-4f0b-8a7e-8f6366183e19', '70892ad0-bb45-4946-a0cf-eea6e504c6c1', '2025-06-23 16:07:12', '2025-06-23 16:08:06', 'https://bpnwodgubpmhhkpoygip.supabase.co/storage/v1/object/public/photos/attendance/A4651396-E58A-4F0B-8A7E-8F6366183E19/clock_in_selfie.jpg', NULL, '2025-06-23 16:07:12', 'c29f90c4-7009-489c-84b3-8f612094021a', true, 'Notes notes', '{https://bpnwodgubpmhhkpoygip.supabase.co/storage/v1/object/public/photos/attendance/A4651396-E58A-4F0B-8A7E-8F6366183E19/work_photo_0.jpg,https://bpnwodgubpmhhkpoygip.supabase.co/storage/v1/object/public/photos/attendance/A4651396-E58A-4F0B-8A7E-8F6366183E19/work_photo_1.jpg}', 'https://bpnwodgubpmhhkpoygip.supabase.co/storage/v1/object/public/photos/attendance/A4651396-E58A-4F0B-8A7E-8F6366183E19/clock_out_selfie.jpg'),
	('27abd0d7-aea4-4b55-bebd-1c1515fb62e4', '7316dafb-c17e-4ac1-b325-ca417a991387', '2025-06-23 19:05:48', NULL, 'https://bpnwodgubpmhhkpoygip.supabase.co/storage/v1/object/public/photos/attendance/27ABD0D7-AEA4-4B55-BEBD-1C1515FB62E4/clock_in_selfie.jpg', NULL, '2025-06-23 19:05:49', 'a4886469-cd64-4b3a-926f-de692af65897', true, NULL, NULL, NULL),
	('64620fb9-d951-45eb-86e9-40bf7dd4b657', '1e43958d-81c2-4468-b567-650b208fccb5', '2025-07-03 22:21:21', '2025-07-03 23:37:25', 'https://bpnwodgubpmhhkpoygip.supabase.co/storage/v1/object/public/photos/attendance/64620FB9-D951-45EB-86E9-40BF7DD4B657/clock_in_selfie.jpg', NULL, '2025-07-03 22:21:22', 'a4886469-cd64-4b3a-926f-de692af65897', true, NULL, NULL, 'https://bpnwodgubpmhhkpoygip.supabase.co/storage/v1/object/public/photos/attendance/64620FB9-D951-45EB-86E9-40BF7DD4B657/clock_out_selfie.jpg'),
	('cddc7860-32f1-4f93-b6f3-ae853517788b', '1e43958d-81c2-4468-b567-650b208fccb5', '2025-07-04 15:47:43', NULL, 'https://bpnwodgubpmhhkpoygip.supabase.co/storage/v1/object/public/photos/attendance/CDDC7860-32F1-4F93-B6F3-AE853517788B/clock_in_selfie.jpg', NULL, '2025-07-04 15:47:44', 'a4886469-cd64-4b3a-926f-de692af65897', true, NULL, NULL, NULL);


--
-- Data for Name: project_phases; Type: TABLE DATA; Schema: api; Owner: postgres
--

INSERT INTO "api"."project_phases" ("id", "project_id", "name", "start_date", "end_date", "description", "created_at", "updated_at") VALUES
	('4ad1dd9c-c641-4db7-bea6-f8dd315b4e5d', 'c29f90c4-7009-489c-84b3-8f612094021a', 'Phase 1 - excavation', NULL, '2025-09-30', '', '2025-07-05 16:45:15+00', '2025-07-05 16:45:16.264983+00'),
	('e71c93aa-5604-421d-ac15-a72584480d95', 'c29f90c4-7009-489c-84b3-8f612094021a', 'Phase 2 - Concrete', '2025-10-01', '2025-01-01', '', '2025-07-05 16:46:21+00', '2025-07-05 16:46:21.765359+00');


--
-- Data for Name: project_drawings; Type: TABLE DATA; Schema: api; Owner: postgres
--

INSERT INTO "api"."project_drawings" ("id", "project_id", "name", "description", "file_path", "file_name", "file_size", "file_type", "uploaded_by", "created_at", "updated_at", "is_active", "phase_id") VALUES
	('e3728ee8-4653-496a-98ce-efda1f4d6cf0', 'a4886469-cd64-4b3a-926f-de692af65897', 'Ground floor', 'Floor: Ground Floor', 'A4886469-CD64-4B3A-926F-DE692AF65897/1608DB53-C2FC-4BB8-8D63-029A03D9A916.pdf', 'BaseMap P2 (Yasmin)[Dec12] Rev 3.pdf', 1351577, 'application/pdf', '227a70ad-7bc2-476e-9487-a7e84692a92b', '2025-06-08 23:13:38.515663+00', '2025-06-08 23:13:38.515663+00', true, NULL),
	('4557f56e-5e73-4b0f-9eb6-670118792564', 'a4886469-cd64-4b3a-926f-de692af65897', 'Drone', 'Floor: Drone', 'A4886469-CD64-4B3A-926F-DE692AF65897/196D0E8B-F44E-4FF9-B6F8-C7B3EE32ED50.jpg', 'Blueprint_1749424846.3310452.jpg', 5260274, 'image/jpeg', '227a70ad-7bc2-476e-9487-a7e84692a92b', '2025-06-08 23:21:11.673977+00', '2025-06-08 23:21:11.673977+00', true, NULL);


--
-- Data for Name: drawing_annotations; Type: TABLE DATA; Schema: api; Owner: postgres
--



--
-- Data for Name: notifications; Type: TABLE DATA; Schema: api; Owner: postgres
--

INSERT INTO "api"."notifications" ("id", "user_id", "title", "message", "type", "related_id", "is_read", "created_at") VALUES
	('1edaf5ec-ab67-4774-a613-f895e0c9ce73', '227a70ad-7bc2-476e-9487-a7e84692a92b', 'New Access Request', 'A new user has requested access: Yaroslav Shevchenko (yaroshev@icloud.com)', 'access_request', 'dde9097c-47f4-439c-b1bb-a413abfe5712', false, '2025-06-06 19:11:33.709153+00'),
	('0facd343-9109-46b1-9ec6-e82217a0d6a5', '1e43958d-81c2-4468-b567-650b208fccb5', 'Test 1', 'Testing swap_request', 'swap_request', NULL, false, '2025-06-06 21:38:56.224793+00'),
	('d5626b44-d454-4e28-b268-6365a0c4e71c', '1e43958d-81c2-4468-b567-650b208fccb5', 'Test 2', 'Testing swap_response', 'swap_response', NULL, false, '2025-06-06 21:38:56.224793+00'),
	('f2867836-603f-41e1-a319-5602e05e6164', '1e43958d-81c2-4468-b567-650b208fccb5', 'Test 3', 'Testing tool_reminder', 'tool_reminder', NULL, false, '2025-06-06 21:38:56.224793+00'),
	('b6fd312e-fbf8-4e0f-9761-8f83d2048fb9', '1e43958d-81c2-4468-b567-650b208fccb5', 'Test 4', 'Testing system_alert', 'system_alert', NULL, false, '2025-06-06 21:38:56.224793+00'),
	('e8a05c49-8cee-424a-a19d-454fb8aa6970', '1e43958d-81c2-4468-b567-650b208fccb5', 'Test 5', 'Testing access_request', 'access_request', NULL, false, '2025-06-06 21:38:56.224793+00'),
	('d846977d-c3ec-49df-bbb0-3c3ddd4e933c', '227a70ad-7bc2-476e-9487-a7e84692a92b', 'New Access Request', 'A new user has requested access: Dimitri Tsonev (dmitri@madnessinc.ca)', 'access_request', '5155ac5c-6f72-4bea-87d2-58e38664e95b', false, '2025-06-06 23:36:16.836621+00'),
	('ec342c30-0c9a-4fce-82bd-7151226ba6eb', '227a70ad-7bc2-476e-9487-a7e84692a92b', 'New Access Request', 'A new user has requested access: Yaroslav Shevchenko (yaroshev@icloud.com)', 'access_request', 'b752ae3b-50d6-4c4c-a109-86a123f55e12', false, '2025-06-12 03:51:32.708497+00'),
	('2aa88dba-79b4-4ce7-b4d5-2899271b8354', '227a70ad-7bc2-476e-9487-a7e84692a92b', 'New Access Request', 'A new user has requested access: Yaroslav Shevchenko (yaroslav.to.hn@gmail.com)', 'access_request', 'dc809e07-e86a-41c0-a72b-5d0d2a9e3a0b', false, '2025-06-12 04:10:41.741349+00'),
	('c9fc24af-fd17-4a18-a183-042b6d0df3de', '227a70ad-7bc2-476e-9487-a7e84692a92b', 'New Access Request', 'A new user has requested access: Yaroslav Shevchenko (yaroshev@icloud.com)', 'access_request', '169da9f4-cb69-43da-9529-ddecfc19ef36', false, '2025-06-12 04:41:19.865696+00'),
	('ff461645-711e-4ec4-b86a-7016f868d924', '227a70ad-7bc2-476e-9487-a7e84692a92b', 'New Access Request', 'A new user has requested access: Yaroslav Shevchenko (yaroshev@icloud.com)', 'access_request', '5e8f1e66-b952-439f-86d6-897042902ea0', false, '2025-06-12 05:00:06.063236+00'),
	('80dee531-d47d-488c-8b90-0b080089e070', '227a70ad-7bc2-476e-9487-a7e84692a92b', 'New Access Request', 'A new user has requested access: Yaroslav Shevchenko (yaroslav.to.hn@gmail.com)', 'access_request', 'bcef1767-5169-42e6-9c24-37006475c332', false, '2025-06-12 05:31:29.066381+00'),
	('e89fa006-5c0e-4740-9d96-dbab3c98327e', '227a70ad-7bc2-476e-9487-a7e84692a92b', 'New Access Request', 'A new user has requested access: Yaroslav Shevchenko (yaroshev@icloud.com)', 'access_request', 'ecb58d2e-db90-49f4-bff6-27cf9ddaa1cc', false, '2025-06-12 05:35:08.451675+00'),
	('7c628dbc-4867-4c30-b3b7-ad84406c9b3f', '227a70ad-7bc2-476e-9487-a7e84692a92b', 'New Access Request', 'A new user has requested access: Yaroslav Shevchenko (yaroslav.to.hn@gmail.com)', 'access_request', 'c5876570-3e31-434f-9b73-18a468d2e52a', false, '2025-06-14 15:05:19.548474+00'),
	('af6c709a-704f-440b-b7cf-8c6c7098b85b', '227a70ad-7bc2-476e-9487-a7e84692a92b', 'New Access Request', 'A new user has requested access: Yaroslav Shevchenko (yaroshev@icloud.com)', 'access_request', 'a3097db4-6aed-4ffd-8452-fc2e035cb290', false, '2025-06-14 15:45:54.876286+00'),
	('ed1f3460-4e4a-45eb-81bf-b4a2362331a0', '227a70ad-7bc2-476e-9487-a7e84692a92b', 'New Access Request', 'A new user has requested access: Yaroslav Shevchenko (yaroslav.to.hn@gmail.com)', 'access_request', '80f04cda-0eb3-4602-a747-f801d60eda57', false, '2025-06-14 15:56:34.859577+00'),
	('c252fdae-8418-40d0-b0a5-3fb893248585', '227a70ad-7bc2-476e-9487-a7e84692a92b', 'New Access Request', 'A new user has requested access: Yaroslav Shevchenko (yaroslav.to.hn@gmail.com)', 'access_request', '2cd613d4-c6ab-4b69-9f9c-3319fd5ddef3', false, '2025-06-14 16:06:23.561595+00'),
	('c6ae7e68-1df0-41f0-ae23-138933ce7e4d', '227a70ad-7bc2-476e-9487-a7e84692a92b', 'New Access Request', 'A new user has requested access: Yaroslav Shevchenko (yaroshev@icloud.com)', 'access_request', '5de53070-ca1d-4cd6-a92b-0bcecd568d23', false, '2025-06-14 16:08:59.394754+00'),
	('cd1d6e45-ce3e-4551-a103-082d1bc5baec', '227a70ad-7bc2-476e-9487-a7e84692a92b', 'New Access Request', 'A new user has requested access: Yaroslav Shevchenko (yaroslav.to.hn@gmail.com)', 'access_request', '8fd40971-2d4e-44cb-ab73-7e6086d950e6', false, '2025-06-14 17:04:54.171991+00'),
	('1ddfeedf-2177-426d-a3e6-6af07e46aea9', '227a70ad-7bc2-476e-9487-a7e84692a92b', 'New Access Request', 'A new user has requested access: Yaroslav Shevchenko (yaroshev@icloud.com)', 'access_request', '4881a24b-38b2-4ec7-b1bb-bedc201407c5', false, '2025-06-14 17:09:08.954254+00'),
	('f747764e-24cb-4ea1-a833-6e603e8ad974', '227a70ad-7bc2-476e-9487-a7e84692a92b', 'New Access Request', 'A new user has requested access: Yaroslav Shevchenko (yaroshev@icloud.com)', 'access_request', 'e5d082e9-5c43-40d4-a2f6-cbd65235a716', false, '2025-06-14 17:14:51.589005+00'),
	('ce58ba5c-65a0-4822-8074-6e0dced71de5', '227a70ad-7bc2-476e-9487-a7e84692a92b', 'New Access Request', 'A new user has requested access: Yaroslav Shevchenko (yaroshev@icloud.com)', 'access_request', 'c6b0126b-9b36-4019-b1fd-f01b5b5f723c', false, '2025-06-14 17:18:46.187812+00'),
	('eafc5741-40fd-4bf8-b71f-2a7e762af421', '227a70ad-7bc2-476e-9487-a7e84692a92b', 'New Access Request', 'A new user has requested access: Yaroslav Shevchenko (yaroshev@icloud.com)', 'access_request', 'a725e83c-4ef9-4d79-90ad-ca05b1509876', false, '2025-06-14 18:12:26.727686+00'),
	('74d81983-37ef-41a8-b3c6-92ee5d8d547b', '227a70ad-7bc2-476e-9487-a7e84692a92b', 'New Access Request', 'A new user has requested access: Yaroslav Shevchenko (yaroshev@icloud.com)', 'access_request', 'e5bf050e-dc6a-4f77-ba02-46054e818aed', false, '2025-06-14 18:17:36.974541+00'),
	('e44f6bdb-3f28-49b9-884b-b30ad66f02f6', '227a70ad-7bc2-476e-9487-a7e84692a92b', 'New Access Request', 'A new user has requested access: Yaroslav Shevchenko (yaroshev@icloud.com)', 'access_request', 'b8c30246-d2fa-4507-9f13-d6ad4b538adf', false, '2025-06-14 18:23:13.180071+00'),
	('001b5ef7-89a7-4b2a-bfb1-87b5f5d33c4f', '227a70ad-7bc2-476e-9487-a7e84692a92b', 'New Access Request', 'A new user has requested access: Yaroslav Shevchenko (yaroshev@icloud.com)', 'access_request', 'de151acd-05af-4903-afb5-f40c7067f7b9', false, '2025-06-14 18:28:15.673944+00'),
	('6c30f570-a679-4ef2-8375-89163eeb6d80', '227a70ad-7bc2-476e-9487-a7e84692a92b', 'New Access Request', 'A new user has requested access: Yaroslav Shevchenko (yaroshev@icloud.com)', 'access_request', '0bd83359-bd2a-461b-b774-1abf67432ab2', false, '2025-06-14 18:41:23.572636+00'),
	('bddfcb38-8ea1-404b-9029-65da37378f22', '227a70ad-7bc2-476e-9487-a7e84692a92b', 'New Access Request', 'A new user has requested access: Yaroslav Shevchenko (yaroshev@icloud.com)', 'access_request', 'dbec10bd-db6d-48f7-b318-51c7a8a8f1b6', false, '2025-06-14 18:49:44.669299+00'),
	('afeca5e2-3bfb-45b6-b596-bfbd7e383bdd', '227a70ad-7bc2-476e-9487-a7e84692a92b', 'New Access Request', 'A new user has requested access: Yaroslav Shevchenko (yaroshev@icloud.com)', 'access_request', '0a159505-0a90-4e42-a1ad-59757be316c6', false, '2025-06-14 19:02:43.36964+00'),
	('41ec55f5-70a0-4361-a4dc-9ec7b52c8125', '227a70ad-7bc2-476e-9487-a7e84692a92b', 'New Access Request', 'A new user has requested access: Yaroslav Shevchenko (yaroshev@icloud.com)', 'access_request', '772b9a04-3ef1-449f-8a55-c79e5181308c', false, '2025-06-14 19:09:14.191799+00'),
	('bd3da59d-9b6a-44db-919e-360c5fb67557', '227a70ad-7bc2-476e-9487-a7e84692a92b', 'New Access Request', 'A new user has requested access: Yaroslav Shevchenko (yaroshev@icloud.com)', 'access_request', '4ffb5aca-c5e4-4d7f-94bb-07c2b20350e0', false, '2025-06-14 19:16:59.918766+00'),
	('8171d260-ee35-43fd-a5ac-33a952a4135c', '227a70ad-7bc2-476e-9487-a7e84692a92b', 'New Access Request', 'A new user has requested access: Yaroslav Shevchenko (yaroshev@icloud.com)', 'access_request', '2336c441-e8a6-4694-83dc-2c36d1a462dd', false, '2025-06-14 19:24:40.727509+00'),
	('2741889b-85c5-4c76-a356-a403712572e2', '227a70ad-7bc2-476e-9487-a7e84692a92b', 'New Access Request', 'A new user has requested access: Yaroslav Shevchenko (yaroshev@icloud.com)', 'access_request', 'f48edeb2-7dc8-47bf-8bd6-d8a268a83096', false, '2025-06-14 19:29:22.196891+00'),
	('7c5810fa-7836-4483-8688-480d8d2173c7', '227a70ad-7bc2-476e-9487-a7e84692a92b', 'New Access Request', 'A new user has requested access: Yaroslav Shevchenko (yaroshev@icloud.com)', 'access_request', '68a444ae-2fda-41e5-925d-957d2a6bfc36', false, '2025-06-14 19:37:43.926905+00'),
	('bcd0441d-2801-48ba-897c-0a5222a56609', '227a70ad-7bc2-476e-9487-a7e84692a92b', 'New Access Request', 'A new user has requested access: Yaroslav Shevchenko (yaroshev@icloud.com)', 'access_request', '8af8149b-12ac-4228-9c36-cc6dd40a6193', false, '2025-06-14 19:52:36.572274+00'),
	('e5d1aee6-f1dd-46ce-91ef-b787bd3ac7f1', '227a70ad-7bc2-476e-9487-a7e84692a92b', 'New Access Request', 'A new user has requested access: Yaroslav Shevchenko (yaroshev@icloud.com)', 'access_request', '462b99d8-147f-4c78-bbbd-24e291c73934', false, '2025-06-14 20:04:28.072451+00'),
	('62751622-3c0b-47fc-9c5a-3e62f6310e3c', '227a70ad-7bc2-476e-9487-a7e84692a92b', 'New Access Request', 'A new user has requested access: Yaroslav Shevchenko (yaroshev@icloud.com)', 'access_request', '9933517f-26ca-40ad-b138-9e22d607bc2d', false, '2025-06-14 20:07:46.950566+00'),
	('32e8d94c-c0f2-41f4-9549-acdf2c4192d2', '227a70ad-7bc2-476e-9487-a7e84692a92b', 'New Access Request', 'A new user has requested access: Mark Shevchenko (mark.shev.11@gmail.com)', 'access_request', 'a44ac58b-81e9-43a5-a2f9-cdc2f3b4a04a', false, '2025-06-14 22:17:33.671809+00'),
	('6c030a58-ce1a-43e5-a669-0d164a2a95d2', '227a70ad-7bc2-476e-9487-a7e84692a92b', 'New Access Request', 'A new user has requested access: Yaroslav Shevchenko (yaroshev@icloud.com)', 'access_request', 'a5b5122f-bdf8-44e2-949e-a0346656639b', false, '2025-06-16 02:55:31.842907+00'),
	('672e4e71-438e-4cde-868c-a1095e6b5e23', '227a70ad-7bc2-476e-9487-a7e84692a92b', 'New Access Request', 'A new user has requested access: Yaroslav Shevchenko (yaroshev@icloud.com)', 'access_request', '9ace12b0-80e1-4ca5-8b2a-486b547d1c98', false, '2025-06-16 03:02:56.416776+00'),
	('8d7be0a9-a704-4a79-a68d-da5cbe549aaf', '227a70ad-7bc2-476e-9487-a7e84692a92b', 'New Access Request', 'A new user has requested access: Yaroslav Shevchenko (yaroshev@icloud.com)', 'access_request', 'd112098e-f279-4da6-96c8-47e8add7bb7d', false, '2025-06-16 03:21:00.294455+00'),
	('68c396ba-de53-4202-9369-4e2d48e814ea', '227a70ad-7bc2-476e-9487-a7e84692a92b', 'New Access Request', 'A new user has requested access: Yaroslav Shevchenko (yaroshev@icloud.com)', 'access_request', 'b77df40e-ced4-4b54-9e94-deac2e76d321', false, '2025-06-16 03:26:20.604079+00'),
	('c789f6d9-c30c-4a38-ac5a-3088aab21e70', '227a70ad-7bc2-476e-9487-a7e84692a92b', 'New Access Request', 'A new user has requested access: Yaroslav Shevchenko (yaroshev@icloud.com)', 'access_request', 'a755a07e-d15a-4318-8878-385f711efa38', false, '2025-06-16 03:31:20.548918+00'),
	('0f5eb296-4a3d-4383-a4e3-b9c8bc962b5f', '227a70ad-7bc2-476e-9487-a7e84692a92b', 'New Access Request', 'A new user has requested access: Yaroslav Shevchenko (yaroshev@icloud.com)', 'access_request', '3269ce0f-ad87-4c0a-81da-0d27d84a0fcb', false, '2025-06-16 03:36:01.221823+00'),
	('fd7fb266-e73e-4d22-8267-9ade95ad8c29', '227a70ad-7bc2-476e-9487-a7e84692a92b', 'New Access Request', 'A new user has requested access: Yaroslav Shevchenko (yaroshev@icloud.com)', 'access_request', '490d7502-ff06-4614-94dc-a4338cb43098', false, '2025-06-16 03:42:55.563015+00'),
	('1bb806e4-9918-4f28-a041-c43587d1e90c', '227a70ad-7bc2-476e-9487-a7e84692a92b', 'New Access Request', 'A new user has requested access: Yaroslav Shevchenko (yaroshev@icloud.com)', 'access_request', 'e6778874-267c-45d1-a7ee-7ebf0d0131e1', false, '2025-06-16 03:52:29.507092+00'),
	('b06e5efb-08f9-4f50-91a9-4c4dc62228d3', '227a70ad-7bc2-476e-9487-a7e84692a92b', 'New Access Request', 'A new user has requested access: Yaroslav Shevchenko (yaroshev@icloud.com)', 'access_request', '7575380c-ed21-431e-8910-43d7e6a17507', false, '2025-06-16 04:05:01.339025+00'),
	('fa3a69f0-280b-4882-bdae-983c97f56e29', '227a70ad-7bc2-476e-9487-a7e84692a92b', 'New Access Request', 'A new user has requested access: Yaroslav Shevchenko (yaroshev@icloud.com)', 'access_request', '4f6ed2d0-dc77-40bb-9556-b870cca175d6', false, '2025-06-16 04:08:58.995653+00'),
	('1d452591-6cf8-4250-a6d5-133c116d42ff', '227a70ad-7bc2-476e-9487-a7e84692a92b', 'New Access Request', 'A new user has requested access: Yaroslav Shevchenko (yaroshev@icloud.com)', 'access_request', '08aabb07-dcc2-45ad-8961-e456177db093', false, '2025-06-16 04:12:32.420815+00'),
	('c338c4a7-b5d0-4f49-a33b-b4febc8f21b7', '227a70ad-7bc2-476e-9487-a7e84692a92b', 'New Access Request', 'A new user has requested access: Yaroslav Shevchenko (yaroshev@icloud.com)', 'access_request', '8d7238f5-5c51-474e-9676-db3ebd3b0b0e', false, '2025-06-16 04:20:09.519137+00'),
	('148d73fd-b8bc-4928-9e27-68dfa4264e01', '227a70ad-7bc2-476e-9487-a7e84692a92b', 'New Access Request', 'A new user has requested access: Yaroslav Shevchenko (yaroshev@icloud.com)', 'access_request', '78834818-7e3a-4438-b402-5756f89c526f', false, '2025-06-19 04:28:51.661177+00'),
	('86865e48-eca4-4613-8fee-bd707ce79ba3', '227a70ad-7bc2-476e-9487-a7e84692a92b', 'New Access Request', 'A new user has requested access: Yaroslav Shevchenko (yaroshev@icloud.com)', 'access_request', '475f2fe4-c208-4183-b3b2-2d8b127076c8', false, '2025-06-19 04:53:16.611854+00'),
	('5a615cd3-36f4-422e-a921-7413552497d7', '227a70ad-7bc2-476e-9487-a7e84692a92b', 'New Access Request', 'A new user has requested access: Yaroslav Shevchenko (yaroshev@icloud.com)', 'access_request', '2f730e5d-6773-4013-90fb-4993c804db52', false, '2025-06-19 05:03:54.147837+00'),
	('3ef54fe8-88e9-4426-848d-23a1402fbbbc', '227a70ad-7bc2-476e-9487-a7e84692a92b', 'New Access Request', 'A new user has requested access: Yaroslav Shevchenko (yaroshev@icloud.com)', 'access_request', '27196ca6-63db-4719-b09d-85f6d2c4fae7', false, '2025-06-19 05:09:50.375277+00'),
	('c125b4c4-ad59-412f-b76a-f99308cb2dfa', '227a70ad-7bc2-476e-9487-a7e84692a92b', 'New Access Request', 'A new user has requested access: Yaroslav Shevchenko (yaroshev@icloud.com)', 'access_request', 'e0db32a0-1d04-4682-b0e2-0b72b4480626', false, '2025-06-19 05:13:52.451631+00'),
	('15cc04c0-2945-4c07-b784-b575f1b76b90', '227a70ad-7bc2-476e-9487-a7e84692a92b', 'New Access Request', 'A new user has requested access: Yaroslav Shevchenko (yaroshev@icloud.com)', 'access_request', '186b9dd6-cd5a-4b55-814c-37726986ad74', false, '2025-06-19 05:17:21.665214+00'),
	('0b89bf3d-7411-4f3b-be3d-344f2676eb45', '227a70ad-7bc2-476e-9487-a7e84692a92b', 'New Access Request', 'A new user has requested access: Yaroslav Shevchenko (yaroshev@icloud.com)', 'access_request', 'a4a0480e-26dd-4e07-977a-fe9a74ceea14', false, '2025-06-19 05:33:23.11271+00'),
	('5562e735-3c91-4370-8577-01e5da368b8d', '227a70ad-7bc2-476e-9487-a7e84692a92b', 'New Access Request', 'A new user has requested access: Yaroslav Shevchenko (yaroshev@icloud.com)', 'access_request', 'daf74094-4f55-4749-ac09-8f2003aabff5', false, '2025-06-19 05:38:12.087758+00'),
	('4479363e-ca00-46c2-a8a6-3b96fbadca88', '227a70ad-7bc2-476e-9487-a7e84692a92b', 'New Access Request', 'A new user has requested access: Yaroslav Shevchenko (yaroshev@icloud.com)', 'access_request', 'e8826446-8dbe-41d1-bf1f-7f3e3566e058', false, '2025-06-19 05:40:40.064579+00'),
	('f5b7cdcc-f4d5-47bb-89e0-0f90317f6a26', '227a70ad-7bc2-476e-9487-a7e84692a92b', 'New Access Request', 'A new user has requested access: Yaroslav Shevchenko (yaroshev@icloud.com)', 'access_request', '02e4ca54-ac21-4fae-a549-a49fd14a05a1', false, '2025-06-19 05:46:39.917149+00'),
	('be7f28d8-d18c-4782-a314-5c1b20bf3de1', '227a70ad-7bc2-476e-9487-a7e84692a92b', 'New Access Request', 'A new user has requested access: Yaroslav Shevchenko (yaroshev@icloud.com)', 'access_request', 'af2628f9-fc90-47c4-88f2-ce448d03e8db', false, '2025-06-19 05:51:55.711562+00'),
	('6985b05a-6530-4d69-a639-8d0f7ba57127', '227a70ad-7bc2-476e-9487-a7e84692a92b', 'New Access Request', 'A new user has requested access: Yaroslav Shevchenko (yaroshev@icloud.com)', 'access_request', '518aa080-d73c-4d40-8503-801d9ad8bbb9', false, '2025-06-19 05:59:49.65797+00'),
	('409c863d-fa16-4d2f-aff9-6e14411bdd06', '70892ad0-bb45-4946-a0cf-eea6e504c6c1', 'Access Approved', 'Your access request has been approved. You can now log in to the application.', 'access_response', '518aa080-d73c-4d40-8503-801d9ad8bbb9', false, '2025-06-19 06:00:14.061596+00'),
	('be2995ee-0cfe-48a6-a5a5-f73a60444b3e', '227a70ad-7bc2-476e-9487-a7e84692a92b', 'New Access Request', 'A new user has requested access: Che-Ann Cadiz (che-ann@madnessinc.ca)', 'access_request', 'b3407c67-eb4e-45dc-9b9f-747cbddf82b9', false, '2025-06-19 21:10:12.810164+00'),
	('f71b68ee-a7c5-433b-91b0-9cde483af586', '70892ad0-bb45-4946-a0cf-eea6e504c6c1', 'New Access Request', 'A new user has requested access: Che-Ann Cadiz (che-ann@madnessinc.ca)', 'access_request', 'b3407c67-eb4e-45dc-9b9f-747cbddf82b9', false, '2025-06-19 21:10:12.810164+00'),
	('d069f4e4-7716-4cef-8c41-556d868e6631', '7316dafb-c17e-4ac1-b325-ca417a991387', 'Access Approved', 'Your access request has been approved. You can now log in to the application.', 'access_response', 'b3407c67-eb4e-45dc-9b9f-747cbddf82b9', false, '2025-06-19 21:11:28.925654+00'),
	('947b9019-2c30-45f5-bc23-fe940a009e47', '227a70ad-7bc2-476e-9487-a7e84692a92b', 'New Access Request', 'A new user has requested access: Dimitri Tsonev (dimitri@madnessinc.ca)', 'access_request', 'eff49bee-62ec-4cb9-ab04-3df28362d4fb', false, '2025-06-19 23:45:30.838514+00'),
	('2b910f8b-6c54-40e7-bde5-53200ef5cf47', '70892ad0-bb45-4946-a0cf-eea6e504c6c1', 'New Access Request', 'A new user has requested access: Dimitri Tsonev (dimitri@madnessinc.ca)', 'access_request', 'eff49bee-62ec-4cb9-ab04-3df28362d4fb', false, '2025-06-19 23:45:30.838514+00'),
	('e2905d3b-b734-4304-8110-55a965f9673b', '7316dafb-c17e-4ac1-b325-ca417a991387', 'New Access Request', 'A new user has requested access: Dimitri Tsonev (dimitri@madnessinc.ca)', 'access_request', 'eff49bee-62ec-4cb9-ab04-3df28362d4fb', false, '2025-06-19 23:45:30.838514+00'),
	('a4b6db1f-b3e9-44c7-aae8-add4b3fad635', '494b11ad-b609-4fa3-b942-bca25ff45763', 'Access Approved', 'Your access request has been approved. You can now log in to the application.', 'access_response', 'eff49bee-62ec-4cb9-ab04-3df28362d4fb', false, '2025-06-20 01:56:40.203097+00'),
	('956fb8b8-6f58-414e-b600-2a5084bfcca2', '227a70ad-7bc2-476e-9487-a7e84692a92b', 'New Access Request', 'A new user has requested access: Jordan Moyah (jordan@madnessinc.ca)', 'access_request', 'ae5b2a89-9d50-4d82-b58e-6e5c90bd751a', false, '2025-06-20 18:57:52.939906+00'),
	('0970657f-6583-435b-a90b-9f407b232ea6', '70892ad0-bb45-4946-a0cf-eea6e504c6c1', 'New Access Request', 'A new user has requested access: Jordan Moyah (jordan@madnessinc.ca)', 'access_request', 'ae5b2a89-9d50-4d82-b58e-6e5c90bd751a', false, '2025-06-20 18:57:52.939906+00'),
	('0602c821-01e1-4216-99d6-8ec9ec1db743', '7316dafb-c17e-4ac1-b325-ca417a991387', 'New Access Request', 'A new user has requested access: Jordan Moyah (jordan@madnessinc.ca)', 'access_request', 'ae5b2a89-9d50-4d82-b58e-6e5c90bd751a', false, '2025-06-20 18:57:52.939906+00'),
	('ef689a69-48ed-454b-8cb0-79f21ee257f2', '494b11ad-b609-4fa3-b942-bca25ff45763', 'New Access Request', 'A new user has requested access: Jordan Moyah (jordan@madnessinc.ca)', 'access_request', 'ae5b2a89-9d50-4d82-b58e-6e5c90bd751a', false, '2025-06-20 18:57:52.939906+00'),
	('209b5b6f-70c8-43a5-ac77-59dc308bb212', '227a70ad-7bc2-476e-9487-a7e84692a92b', 'New Access Request', 'A new user has requested access: Yaroslav Shevchenko (yaroslav.to.hn@gmail.com)', 'access_request', 'b12f2bc5-8eec-4430-a2a5-756e974e4fd5', false, '2025-06-20 19:07:53.280074+00'),
	('de15f40e-aca5-479d-83ea-f776bf0476f4', '70892ad0-bb45-4946-a0cf-eea6e504c6c1', 'New Access Request', 'A new user has requested access: Yaroslav Shevchenko (yaroslav.to.hn@gmail.com)', 'access_request', 'b12f2bc5-8eec-4430-a2a5-756e974e4fd5', false, '2025-06-20 19:07:53.280074+00'),
	('363b8522-962e-439a-ba6a-5de5c1a808b6', '7316dafb-c17e-4ac1-b325-ca417a991387', 'New Access Request', 'A new user has requested access: Yaroslav Shevchenko (yaroslav.to.hn@gmail.com)', 'access_request', 'b12f2bc5-8eec-4430-a2a5-756e974e4fd5', false, '2025-06-20 19:07:53.280074+00'),
	('bdb704dd-03e9-4562-8b63-3b71a370eea0', '494b11ad-b609-4fa3-b942-bca25ff45763', 'New Access Request', 'A new user has requested access: Yaroslav Shevchenko (yaroslav.to.hn@gmail.com)', 'access_request', 'b12f2bc5-8eec-4430-a2a5-756e974e4fd5', false, '2025-06-20 19:07:53.280074+00'),
	('7e020e81-e272-413b-a1d6-16bb9e27f7c1', 'fbfa613a-a5b7-4b5c-bdbc-5fe3fe5acbb5', 'Access Approved', 'Your access request has been approved. You can now log in to the application.', 'access_response', 'ae5b2a89-9d50-4d82-b58e-6e5c90bd751a', false, '2025-06-20 19:08:26.879346+00'),
	('3e31675e-b797-493f-a33e-018b1e3b4901', '227a70ad-7bc2-476e-9487-a7e84692a92b', 'New Access Request', 'A new user has requested access: Example 1 (example1@example.com)', 'access_request', '27e5e58b-18de-4aa3-b632-cafe9241e891', false, '2025-06-20 20:29:29.57755+00'),
	('bd74b033-2f50-46f2-b3d8-c6750740bc95', '70892ad0-bb45-4946-a0cf-eea6e504c6c1', 'New Access Request', 'A new user has requested access: Example 1 (example1@example.com)', 'access_request', '27e5e58b-18de-4aa3-b632-cafe9241e891', false, '2025-06-20 20:29:29.57755+00'),
	('5b4852bb-1256-4119-833c-842c13a4ea2d', '7316dafb-c17e-4ac1-b325-ca417a991387', 'New Access Request', 'A new user has requested access: Example 1 (example1@example.com)', 'access_request', '27e5e58b-18de-4aa3-b632-cafe9241e891', false, '2025-06-20 20:29:29.57755+00'),
	('c39bf460-954c-4cea-a2cc-f83d688dd0e1', '494b11ad-b609-4fa3-b942-bca25ff45763', 'New Access Request', 'A new user has requested access: Example 1 (example1@example.com)', 'access_request', '27e5e58b-18de-4aa3-b632-cafe9241e891', false, '2025-06-20 20:29:29.57755+00'),
	('3c0a53ff-4afb-46b0-b632-aa2774f32eff', 'fbfa613a-a5b7-4b5c-bdbc-5fe3fe5acbb5', 'New Access Request', 'A new user has requested access: Example 1 (example1@example.com)', 'access_request', '27e5e58b-18de-4aa3-b632-cafe9241e891', false, '2025-06-20 20:29:29.57755+00'),
	('b9bd539b-4886-4dea-b6ea-15f499501547', '227a70ad-7bc2-476e-9487-a7e84692a92b', 'New Access Request', 'A new user has requested access: Example 2 (example2@example.com)', 'access_request', '278d0da8-b5bd-4c8f-b2c8-ce5d65ef31be', false, '2025-06-20 20:30:03.684574+00'),
	('ccc7edd5-f2ff-428a-b701-27c235cb3a6f', '70892ad0-bb45-4946-a0cf-eea6e504c6c1', 'New Access Request', 'A new user has requested access: Example 2 (example2@example.com)', 'access_request', '278d0da8-b5bd-4c8f-b2c8-ce5d65ef31be', false, '2025-06-20 20:30:03.684574+00'),
	('b1ed232f-3681-4503-970e-aea52278649e', '7316dafb-c17e-4ac1-b325-ca417a991387', 'New Access Request', 'A new user has requested access: Example 2 (example2@example.com)', 'access_request', '278d0da8-b5bd-4c8f-b2c8-ce5d65ef31be', false, '2025-06-20 20:30:03.684574+00'),
	('045d4f64-e5d0-4f5c-aff4-92dc05a20a3e', '494b11ad-b609-4fa3-b942-bca25ff45763', 'New Access Request', 'A new user has requested access: Example 2 (example2@example.com)', 'access_request', '278d0da8-b5bd-4c8f-b2c8-ce5d65ef31be', false, '2025-06-20 20:30:03.684574+00'),
	('06d3327f-432a-4619-98fc-cbe231ee8d54', 'fbfa613a-a5b7-4b5c-bdbc-5fe3fe5acbb5', 'New Access Request', 'A new user has requested access: Example 2 (example2@example.com)', 'access_request', '278d0da8-b5bd-4c8f-b2c8-ce5d65ef31be', false, '2025-06-20 20:30:03.684574+00'),
	('a7f31150-aa3a-4705-9d4d-def124af2c09', '227a70ad-7bc2-476e-9487-a7e84692a92b', 'New Access Request', 'A new user has requested access: Example 3 (example3@example.com)', 'access_request', 'f6e304ff-a63b-4574-a879-d47c98ccbe9b', false, '2025-06-20 20:30:34.105425+00'),
	('2d10be89-2fdb-468d-ae2b-b63f2bbf1a43', '70892ad0-bb45-4946-a0cf-eea6e504c6c1', 'New Access Request', 'A new user has requested access: Example 3 (example3@example.com)', 'access_request', 'f6e304ff-a63b-4574-a879-d47c98ccbe9b', false, '2025-06-20 20:30:34.105425+00'),
	('eaf275ea-7016-4f82-a8a4-f342ecba577f', '7316dafb-c17e-4ac1-b325-ca417a991387', 'New Access Request', 'A new user has requested access: Example 3 (example3@example.com)', 'access_request', 'f6e304ff-a63b-4574-a879-d47c98ccbe9b', false, '2025-06-20 20:30:34.105425+00'),
	('358c367b-1fda-4cf4-a64e-7e2f09e4a1f2', '494b11ad-b609-4fa3-b942-bca25ff45763', 'New Access Request', 'A new user has requested access: Example 3 (example3@example.com)', 'access_request', 'f6e304ff-a63b-4574-a879-d47c98ccbe9b', false, '2025-06-20 20:30:34.105425+00'),
	('3bbbcf5d-4616-4f65-bebc-22b8374283ca', 'fbfa613a-a5b7-4b5c-bdbc-5fe3fe5acbb5', 'New Access Request', 'A new user has requested access: Example 3 (example3@example.com)', 'access_request', 'f6e304ff-a63b-4574-a879-d47c98ccbe9b', false, '2025-06-20 20:30:34.105425+00'),
	('aaf226d1-9096-4adb-88f8-29da1ed80332', '227a70ad-7bc2-476e-9487-a7e84692a92b', 'New Access Request', 'A new user has requested access: Sebastian Ramos (sebas.tian.ramos@outlook.com)', 'access_request', '5569e5c6-69e7-400d-8422-aa776ca9c6a1', false, '2025-06-23 02:12:41.553232+00'),
	('4a323548-f1ec-4b00-9644-02fd7475b77d', '70892ad0-bb45-4946-a0cf-eea6e504c6c1', 'New Access Request', 'A new user has requested access: Sebastian Ramos (sebas.tian.ramos@outlook.com)', 'access_request', '5569e5c6-69e7-400d-8422-aa776ca9c6a1', false, '2025-06-23 02:12:41.553232+00'),
	('51870569-8561-44e9-b061-1ecf249ca902', '7316dafb-c17e-4ac1-b325-ca417a991387', 'New Access Request', 'A new user has requested access: Sebastian Ramos (sebas.tian.ramos@outlook.com)', 'access_request', '5569e5c6-69e7-400d-8422-aa776ca9c6a1', false, '2025-06-23 02:12:41.553232+00'),
	('bca63bf1-43d6-4c1a-bb32-5fd405951836', '494b11ad-b609-4fa3-b942-bca25ff45763', 'New Access Request', 'A new user has requested access: Sebastian Ramos (sebas.tian.ramos@outlook.com)', 'access_request', '5569e5c6-69e7-400d-8422-aa776ca9c6a1', false, '2025-06-23 02:12:41.553232+00'),
	('fb145345-71c3-413a-adb6-feacfcc69ef8', 'fbfa613a-a5b7-4b5c-bdbc-5fe3fe5acbb5', 'New Access Request', 'A new user has requested access: Sebastian Ramos (sebas.tian.ramos@outlook.com)', 'access_request', '5569e5c6-69e7-400d-8422-aa776ca9c6a1', false, '2025-06-23 02:12:41.553232+00'),
	('f883d7bb-609b-4d96-9c03-1ef4bb5d5374', 'ef4cf875-06a7-4851-baf3-31db18de2ce4', 'Access Approved', 'Your access request has been approved. You can now log in to the application.', 'access_response', '5569e5c6-69e7-400d-8422-aa776ca9c6a1', false, '2025-06-23 13:15:22.348232+00'),
	('110e0b9c-f24c-45d5-8e30-af90103ac97f', '227a70ad-7bc2-476e-9487-a7e84692a92b', 'New Access Request', 'A new user has requested access: Bruno Belzile (formwork666@gmail.com)', 'access_request', '1c66f4ff-cf13-4f35-8513-978087812c0b', false, '2025-06-23 14:15:09.192533+00'),
	('2f0c8180-7343-4d14-9bbb-c9bcf23df87e', '70892ad0-bb45-4946-a0cf-eea6e504c6c1', 'New Access Request', 'A new user has requested access: Bruno Belzile (formwork666@gmail.com)', 'access_request', '1c66f4ff-cf13-4f35-8513-978087812c0b', false, '2025-06-23 14:15:09.192533+00'),
	('1d2b125d-3ee2-4f9e-90ee-b5e091c810dc', '7316dafb-c17e-4ac1-b325-ca417a991387', 'New Access Request', 'A new user has requested access: Bruno Belzile (formwork666@gmail.com)', 'access_request', '1c66f4ff-cf13-4f35-8513-978087812c0b', false, '2025-06-23 14:15:09.192533+00'),
	('0d3df7f7-c70f-412c-bb61-6b3b6dcce1a3', '494b11ad-b609-4fa3-b942-bca25ff45763', 'New Access Request', 'A new user has requested access: Bruno Belzile (formwork666@gmail.com)', 'access_request', '1c66f4ff-cf13-4f35-8513-978087812c0b', false, '2025-06-23 14:15:09.192533+00'),
	('cf788c8c-d645-4d4f-a9f4-78aa052885ea', 'fbfa613a-a5b7-4b5c-bdbc-5fe3fe5acbb5', 'New Access Request', 'A new user has requested access: Bruno Belzile (formwork666@gmail.com)', 'access_request', '1c66f4ff-cf13-4f35-8513-978087812c0b', false, '2025-06-23 14:15:09.192533+00'),
	('1eedc41e-9314-48bb-b5d9-6f4435c50792', '7a912f31-3979-492b-b1d6-b32e78507721', 'Access Approved', 'Your access request has been approved. You can now log in to the application.', 'access_response', '1c66f4ff-cf13-4f35-8513-978087812c0b', false, '2025-06-23 14:15:52.871019+00'),
	('aaf5a0cc-dc1c-4b3e-a900-e8757d0581a3', 'dcf50a40-8f54-4b12-a81c-65409d13e086', 'Welcome to MFC!', 'Your account has been activated. Check your email for login instructions.', 'access_request', NULL, false, '2025-06-30 19:53:26+00');


--
-- Data for Name: positions; Type: TABLE DATA; Schema: api; Owner: postgres
--

INSERT INTO "api"."positions" ("id", "title", "description", "department", "level", "created_by", "created_at", "updated_at", "is_active") VALUES
	('ab7ab926-cc0c-4e98-b196-40dacf8d02e8', 'Project Manager', 'Responsible for overseeing projects from start to finish', 'Management', 'mid', '7316dafb-c17e-4ac1-b325-ca417a991387', '2025-06-30 21:17:51.731656+00', '2025-06-30 21:17:51.731656+00', true),
	('8e5e977b-30e6-44ca-8fec-3fbd3e3e19f1', 'Senior Developer', 'Lead developer responsible for complex development tasks', 'Engineering', 'senior', '7316dafb-c17e-4ac1-b325-ca417a991387', '2025-06-30 21:17:51.731656+00', '2025-06-30 21:17:51.731656+00', true),
	('7efef2ab-61f2-45c7-8eca-86d8bd51ada3', 'Site Foreman', 'Supervises construction work on-site', 'Construction', 'mid', '7316dafb-c17e-4ac1-b325-ca417a991387', '2025-06-30 21:17:51.731656+00', '2025-06-30 21:17:51.731656+00', true),
	('93d25837-dd0e-43da-81bb-5a95a4a2935d', 'Client Relations Manager', 'Manages client relationships and communications', 'Client Services', 'mid', '7316dafb-c17e-4ac1-b325-ca417a991387', '2025-06-30 21:17:51.731656+00', '2025-06-30 21:17:51.731656+00', true);


--
-- Data for Name: teams; Type: TABLE DATA; Schema: api; Owner: postgres
--

INSERT INTO "api"."teams" ("id", "name", "description", "created_by", "created_at", "updated_at", "is_active") VALUES
	('0d4a498a-e792-4ea8-8c1d-34f22ec7d9f4', 'Sample Team', 'A sample team for testing', '227a70ad-7bc2-476e-9487-a7e84692a92b', '2025-06-07 21:36:12.913486+00', '2025-06-07 21:36:12.913486+00', true),
	('fe8b1d47-4053-4cb2-b1a0-62e95e5025dd', 'Management Team', 'This team is about to make this company #1 Canada’s builder. Let’s go!', '70892ad0-bb45-4946-a0cf-eea6e504c6c1', '2025-07-01 13:37:14+00', '2025-07-01 13:37:14+00', true);


--
-- Data for Name: project_teams; Type: TABLE DATA; Schema: api; Owner: postgres
--



--
-- Data for Name: task_categories; Type: TABLE DATA; Schema: api; Owner: postgres
--

INSERT INTO "api"."task_categories" ("id", "name", "description", "color", "icon", "is_active", "created_at", "updated_at") VALUES
	('699163c0-140a-4f78-b693-fe483a66baf7', 'Foundation', 'Foundation and concrete work', '#8B5CF6', 'building.2', true, '2025-06-30 21:53:23.201003+00', '2025-06-30 21:53:23.201003+00'),
	('19bad7d6-5ad2-406a-9fc1-363c4de9b819', 'Framing', 'Structural framing and carpentry', '#F59E0B', 'hammer', true, '2025-06-30 21:53:23.201003+00', '2025-06-30 21:53:23.201003+00'),
	('fbe7cb69-a75f-4a83-bd1b-19bb0c77c57c', 'Electrical', 'Electrical systems and wiring', '#EF4444', 'bolt', true, '2025-06-30 21:53:23.201003+00', '2025-06-30 21:53:23.201003+00'),
	('e0c4071b-fac0-482c-903a-02f9e6961d74', 'Plumbing', 'Plumbing and water systems', '#3B82F6', 'drop', true, '2025-06-30 21:53:23.201003+00', '2025-06-30 21:53:23.201003+00'),
	('fbec6c67-e967-4286-b306-e0f0ec5cf094', 'HVAC', 'Heating, ventilation, and air conditioning', '#10B981', 'wind', true, '2025-06-30 21:53:23.201003+00', '2025-06-30 21:53:23.201003+00'),
	('431868e0-12b7-4965-b5d9-50099740fb31', 'Roofing', 'Roofing and weatherproofing', '#6B7280', 'house', true, '2025-06-30 21:53:23.201003+00', '2025-06-30 21:53:23.201003+00'),
	('27df71f9-a264-45a9-99fc-92ec321d98fb', 'Insulation', 'Insulation and thermal barriers', '#F97316', 'shield', true, '2025-06-30 21:53:23.201003+00', '2025-06-30 21:53:23.201003+00'),
	('81b7fcca-80c0-4c38-88fa-aab875586c0e', 'Drywall', 'Drywall installation and finishing', '#84CC16', 'rectangle', true, '2025-06-30 21:53:23.201003+00', '2025-06-30 21:53:23.201003+00'),
	('6c879b13-9ef3-4f1b-a73c-419d96ef513f', 'Flooring', 'Floor installation and finishing', '#8B5CF6', 'square', true, '2025-06-30 21:53:23.201003+00', '2025-06-30 21:53:23.201003+00'),
	('9632ed44-f649-4a4e-91b2-b12c97ad4539', 'Exterior', 'Exterior work and landscaping', '#059669', 'tree', true, '2025-06-30 21:53:23.201003+00', '2025-06-30 21:53:23.201003+00'),
	('e476ad2d-c618-4067-ab4f-47a04a124780', 'Safety', 'Safety inspections and compliance', '#DC2626', 'exclamationmark.triangle', true, '2025-06-30 21:53:23.201003+00', '2025-06-30 21:53:23.201003+00'),
	('e9c3b653-c3e8-4308-828b-8fcc2770a697', 'Quality Control', 'Quality inspections and testing', '#7C3AED', 'checkmark.seal', true, '2025-06-30 21:53:23.201003+00', '2025-06-30 21:53:23.201003+00'),
	('63c48dd8-34e0-4ccf-b526-7f37bb6530cd', 'Documentation', 'Project documentation and reporting', '#6366F1', 'doc', true, '2025-06-30 21:53:23.201003+00', '2025-06-30 21:53:23.201003+00'),
	('21c70ff7-68cb-41a3-b597-6103ba9a88dc', 'Client Communication', 'Client meetings and updates', '#EC4899', 'person.2', true, '2025-06-30 21:53:23.201003+00', '2025-06-30 21:53:23.201003+00'),
	('c778a517-b78c-4a51-bf9e-7a7a15733aba', 'Material Management', 'Material ordering and delivery', '#F59E0B', 'shippingbox', true, '2025-06-30 21:53:23.201003+00', '2025-06-30 21:53:23.201003+00');


--
-- Data for Name: task_templates; Type: TABLE DATA; Schema: api; Owner: postgres
--

INSERT INTO "api"."task_templates" ("id", "name", "description", "category_id", "default_priority", "estimated_hours", "location", "safety_requirements", "materials_needed", "instructions", "created_by", "created_at", "updated_at", "is_active") VALUES
	('3f68d8b6-2b33-4544-8eb9-b0b44385c5fa', 'Foundation Inspection', 'Complete foundation inspection checklist before concrete pour', '699163c0-140a-4f78-b693-fe483a66baf7', 'high', 2.00, NULL, 'Safety vest, hard hat, safety boots required', 'Measuring tape, level, inspection forms', 'Verify all forms are secure, check reinforcement placement, measure dimensions according to plans', '7316dafb-c17e-4ac1-b325-ca417a991387', '2025-06-30 21:54:45.46577+00', '2025-06-30 21:54:45.46577+00', true),
	('e75cec4e-0edb-496d-9b42-109605d34d6d', 'Daily Safety Check', 'Morning safety inspection of work area and equipment', 'e476ad2d-c618-4067-ab4f-47a04a124780', 'urgent', 0.50, NULL, 'Full PPE required for site inspection', 'Safety checklist, camera for documentation', 'Inspect all work areas for hazards, check equipment condition, verify PPE compliance', '7316dafb-c17e-4ac1-b325-ca417a991387', '2025-06-30 21:54:45.46577+00', '2025-06-30 21:54:45.46577+00', true),
	('ee9e9bdc-0e98-4db2-9315-b3715933300c', 'End of Day Quality Check', 'Review work completed and document progress', 'e9c3b653-c3e8-4308-828b-8fcc2770a697', 'medium', 1.00, NULL, 'Standard PPE', 'Camera, measuring tools, quality forms', 'Review all work completed during the day, take progress photos, note any issues or deviations', '7316dafb-c17e-4ac1-b325-ca417a991387', '2025-06-30 21:54:45.46577+00', '2025-06-30 21:54:45.46577+00', true);


--
-- Data for Name: tasks; Type: TABLE DATA; Schema: api; Owner: postgres
--

INSERT INTO "api"."tasks" ("id", "title", "description", "category_id", "project_id", "priority", "status", "assigned_to", "created_by", "due_date", "completed_at", "estimated_hours", "actual_hours", "location", "safety_requirements", "materials_needed", "dependencies", "created_at", "updated_at", "is_active", "instructions", "template_id", "layer_id", "annotation_x", "annotation_y", "task_photo_id") VALUES
	('e549e315-d6ed-471d-9eeb-77605d7d2670', '16’ column', 'Get it done ', NULL, 'a4886469-cd64-4b3a-926f-de692af65897', 'medium', 'upcoming', '70892ad0-bb45-4946-a0cf-eea6e504c6c1', '70892ad0-bb45-4946-a0cf-eea6e504c6c1', NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, '2025-07-04 23:25:02+00', '2025-07-04 23:25:03.49431+00', true, NULL, NULL, NULL, 226.3333282470703, 478, '4557f56e-5e73-4b0f-9eb6-670118792564'),
	('e37328f7-e6d2-41af-853f-fd39c6991baf', 'Test task', 'Up for grabs', NULL, NULL, 'medium', 'completed', NULL, '70892ad0-bb45-4946-a0cf-eea6e504c6c1', '2025-07-04 16:11:00+00', '2025-07-03 18:38:51+00', NULL, NULL, NULL, NULL, NULL, NULL, '2025-07-03 16:12:06+00', '2025-07-03 18:38:51.664082+00', true, NULL, NULL, NULL, NULL, NULL, NULL),
	('b355ad15-89f0-4753-9733-934919a82d6f', 'Yaro this one is for you', 'Aha oh yeah', NULL, 'a4886469-cd64-4b3a-926f-de692af65897', 'low', 'completed', '70892ad0-bb45-4946-a0cf-eea6e504c6c1', '70892ad0-bb45-4946-a0cf-eea6e504c6c1', '2025-07-01 22:30:00+00', '2025-07-03 23:28:30+00', NULL, NULL, NULL, NULL, NULL, NULL, '2025-07-01 22:17:04+00', '2025-07-03 23:28:30.751176+00', true, NULL, NULL, NULL, NULL, NULL, NULL),
	('23fca464-5934-4712-9519-4c298befc951', 'Form 16’ Column', 'Do as per drawing. Confirm with Bruno if done right', NULL, 'a4886469-cd64-4b3a-926f-de692af65897', 'urgent', 'upcoming', '70892ad0-bb45-4946-a0cf-eea6e504c6c1', '70892ad0-bb45-4946-a0cf-eea6e504c6c1', NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, '2025-07-04 21:55:06+00', '2025-07-04 21:55:06.68751+00', true, NULL, NULL, NULL, 246.66665649414062, 535.6666564941406, '4557f56e-5e73-4b0f-9eb6-670118792564'),
	('0e957766-cdd6-4853-90e5-6750a332d281', 'Task 999', '', NULL, 'a4886469-cd64-4b3a-926f-de692af65897', 'medium', 'upcoming', '70892ad0-bb45-4946-a0cf-eea6e504c6c1', '70892ad0-bb45-4946-a0cf-eea6e504c6c1', NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, '2025-07-04 23:50:08+00', '2025-07-04 23:50:09.101001+00', true, NULL, NULL, NULL, 216.66665649414062, 313, NULL),
	('0845a264-e363-43ea-805d-dd9e0dc36d7f', 'Fix core', 'Core needs action', NULL, 'a4886469-cd64-4b3a-926f-de692af65897', 'medium', 'active', '70892ad0-bb45-4946-a0cf-eea6e504c6c1', '70892ad0-bb45-4946-a0cf-eea6e504c6c1', NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, '2025-07-04 23:51:31+00', '2025-07-06 05:47:15.130314+00', true, NULL, NULL, NULL, 211, 324, NULL),
	('67b13a54-1562-4507-be49-98ec95eaa3c0', 'Very important task', 'Extremely important ', NULL, 'a4886469-cd64-4b3a-926f-de692af65897', 'medium', 'active', '70892ad0-bb45-4946-a0cf-eea6e504c6c1', '70892ad0-bb45-4946-a0cf-eea6e504c6c1', NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, '2025-07-06 05:14:25+00', '2025-07-06 05:47:44.54463+00', true, NULL, NULL, '4557f56e-5e73-4b0f-9eb6-670118792564', 249.3333282470703, 457.3333282470703, NULL),
	('cdaba269-80ad-4f6c-bc70-a826a8667876', 'Task test', '', NULL, 'a4886469-cd64-4b3a-926f-de692af65897', 'medium', 'active', '70892ad0-bb45-4946-a0cf-eea6e504c6c1', '70892ad0-bb45-4946-a0cf-eea6e504c6c1', NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, '2025-07-04 23:11:08+00', '2025-07-06 05:48:01.905321+00', true, NULL, NULL, NULL, 229, 433, '4557f56e-5e73-4b0f-9eb6-670118792564'),
	('782ba731-1e11-4682-ac51-7d9c869b653f', 'Task 12', '12345', NULL, NULL, 'medium', 'active', '70892ad0-bb45-4946-a0cf-eea6e504c6c1', '70892ad0-bb45-4946-a0cf-eea6e504c6c1', '2025-07-02 22:30:00+00', '2025-07-03 18:47:30+00', NULL, NULL, NULL, NULL, NULL, NULL, '2025-07-02 19:55:32+00', '2025-07-06 05:48:10.300016+00', true, NULL, NULL, NULL, NULL, NULL, NULL),
	('25b16c94-2796-410f-baa5-35b3a940cd64', 'Title of the task is 1', 'Triple one ', NULL, 'a4886469-cd64-4b3a-926f-de692af65897', 'urgent', 'active', '70892ad0-bb45-4946-a0cf-eea6e504c6c1', '70892ad0-bb45-4946-a0cf-eea6e504c6c1', NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, '2025-07-03 20:11:29+00', '2025-07-06 05:48:17.277482+00', true, NULL, NULL, NULL, NULL, NULL, NULL),
	('e3175859-25f9-4827-9652-617c8a883ce9', 'Task zero', 'To be deleted', NULL, 'a4886469-cd64-4b3a-926f-de692af65897', 'medium', 'upcoming', '70892ad0-bb45-4946-a0cf-eea6e504c6c1', '70892ad0-bb45-4946-a0cf-eea6e504c6c1', NULL, NULL, 1.00, NULL, NULL, NULL, NULL, NULL, '2025-07-06 06:02:00+00', '2025-07-06 06:02:00.17378+00', true, NULL, NULL, '4557f56e-5e73-4b0f-9eb6-670118792564', 238, 389, NULL);


--
-- Data for Name: task_attachments; Type: TABLE DATA; Schema: api; Owner: postgres
--

INSERT INTO "api"."task_attachments" ("id", "task_id", "file_name", "file_path", "file_size", "file_type", "uploaded_by", "created_at") VALUES
	('0c654950-1606-40ed-b2b7-9515aeac18bf', 'b355ad15-89f0-4753-9733-934919a82d6f', '6657A465-AD83-4AA6-A1E2-AF3C566B7C6A.jpg', 'tasks/B355AD15-89F0-4753-9733-934919A82D6F/C4E972B8-B617-481F-8EDA-679D34A8046F_6657A465-AD83-4AA6-A1E2-AF3C566B7C6A.jpg', 302744, 'public.jpeg', '70892ad0-bb45-4946-a0cf-eea6e504c6c1', '2025-07-03 23:27:26+00');


--
-- Data for Name: task_checklist_items; Type: TABLE DATA; Schema: api; Owner: postgres
--



--
-- Data for Name: task_checklist_templates; Type: TABLE DATA; Schema: api; Owner: postgres
--

INSERT INTO "api"."task_checklist_templates" ("id", "template_id", "item_text", "is_required", "sort_order") VALUES
	('cea2b10f-2b44-4a33-ab61-af684c867cec', '3f68d8b6-2b33-4544-8eb9-b0b44385c5fa', 'Check form alignment and level', true, 1),
	('8d125985-4e0f-423f-ae16-5c94fd13a080', '3f68d8b6-2b33-4544-8eb9-b0b44385c5fa', 'Verify reinforcement placement and spacing', true, 2),
	('78aaf009-42c5-4695-9df1-1cebd717b0fe', '3f68d8b6-2b33-4544-8eb9-b0b44385c5fa', 'Measure foundation dimensions', true, 3),
	('87e16413-d36b-4eed-99f6-764c1672003c', '3f68d8b6-2b33-4544-8eb9-b0b44385c5fa', 'Check for proper drainage slope', true, 4),
	('099e4a3c-9ed9-4e18-9992-ccbc6bf9d28b', '3f68d8b6-2b33-4544-8eb9-b0b44385c5fa', 'Take before photos', false, 5),
	('e19637a0-5b67-4369-842b-20d57ecab750', '3f68d8b6-2b33-4544-8eb9-b0b44385c5fa', 'Complete inspection form', true, 6),
	('e603fc30-414f-4bc3-8c3d-57c1b27bfc23', 'e75cec4e-0edb-496d-9b42-109605d34d6d', 'Check scaffolding and fall protection', true, 1),
	('6ebb8c90-3991-4bc2-9359-bee05bfb973d', 'e75cec4e-0edb-496d-9b42-109605d34d6d', 'Inspect electrical equipment and cords', true, 2),
	('4623aea0-a457-431c-ad5e-ebc6945e0580', 'e75cec4e-0edb-496d-9b42-109605d34d6d', 'Verify first aid kit is stocked', true, 3),
	('5e0041f2-499f-47a9-b824-83c381aaec56', 'e75cec4e-0edb-496d-9b42-109605d34d6d', 'Check for proper signage and barriers', true, 4),
	('a83ab6c2-245c-446e-a684-f6701bc5d1e8', 'e75cec4e-0edb-496d-9b42-109605d34d6d', 'Document any safety concerns with photos', false, 5),
	('bd4caa78-059a-40df-834e-eed4bcd25613', 'ee9e9bdc-0e98-4db2-9315-b3715933300c', 'Review work against plans and specifications', true, 1),
	('dc1e2aff-3103-4781-b984-9dea58d288cf', 'ee9e9bdc-0e98-4db2-9315-b3715933300c', 'Take progress photos', true, 2),
	('ea5b0bb6-67c4-4ed4-a02e-72afb8862055', 'ee9e9bdc-0e98-4db2-9315-b3715933300c', 'Document any issues or deviations', true, 3),
	('4b327053-18c7-4cd3-a3be-5549bfd37695', 'ee9e9bdc-0e98-4db2-9315-b3715933300c', 'Update project timeline if needed', false, 4),
	('e3d2b7bb-5ac7-4e00-83a9-eea06bdc2f2c', 'ee9e9bdc-0e98-4db2-9315-b3715933300c', 'Prepare materials list for next day', false, 5);


--
-- Data for Name: task_drawings; Type: TABLE DATA; Schema: api; Owner: postgres
--



--
-- Data for Name: task_team_assignments; Type: TABLE DATA; Schema: api; Owner: postgres
--



--
-- Data for Name: task_updates; Type: TABLE DATA; Schema: api; Owner: postgres
--

INSERT INTO "api"."task_updates" ("id", "task_id", "updated_by", "update_type", "content", "old_value", "new_value", "photo_url", "hours_logged", "created_at") VALUES
	('f4679550-ed7d-435f-9932-23ee8a2ef4dd', 'b355ad15-89f0-4753-9733-934919a82d6f', '70892ad0-bb45-4946-a0cf-eea6e504c6c1', 'comment', 'Fuck me', NULL, NULL, NULL, NULL, '2025-07-01 22:26:07+00'),
	('7d563ff9-d61d-4a0d-b113-36fee3f81588', 'b355ad15-89f0-4753-9733-934919a82d6f', '70892ad0-bb45-4946-a0cf-eea6e504c6c1', 'comment', 'Well fuck you too', NULL, NULL, NULL, NULL, '2025-07-01 22:26:18+00'),
	('fe07939c-afe8-4b7f-9e09-0aaffecb8770', 'b355ad15-89f0-4753-9733-934919a82d6f', '70892ad0-bb45-4946-a0cf-eea6e504c6c1', 'comment', 'Sure everyone’s a fucker', NULL, NULL, NULL, NULL, '2025-07-02 19:11:30+00'),
	('2c6b3421-58a4-40a9-9dbd-689d1f9a6129', 'b355ad15-89f0-4753-9733-934919a82d6f', '70892ad0-bb45-4946-a0cf-eea6e504c6c1', 'comment', 'Alright let’s if this works', NULL, NULL, NULL, NULL, '2025-07-03 23:26:44+00'),
	('4966f0dc-cd0b-4ee5-b00c-25675644d25e', 'b355ad15-89f0-4753-9733-934919a82d6f', '70892ad0-bb45-4946-a0cf-eea6e504c6c1', 'comment', 'Comment', NULL, NULL, NULL, NULL, '2025-07-03 23:27:27+00'),
	('72313149-1ff8-4a25-b85f-657914111586', '25b16c94-2796-410f-baa5-35b3a940cd64', '70892ad0-bb45-4946-a0cf-eea6e504c6c1', 'comment', 'Hello this is testing comment for Mark', NULL, NULL, NULL, NULL, '2025-07-03 23:30:45+00'),
	('585ce50c-091d-4be7-b028-af3e892fb654', '782ba731-1e11-4682-ac51-7d9c869b653f', '70892ad0-bb45-4946-a0cf-eea6e504c6c1', 'comment', 'Let’s write a comment and see if this works', NULL, NULL, NULL, NULL, '2025-07-04 23:58:16+00');


--
-- Data for Name: team_members; Type: TABLE DATA; Schema: api; Owner: postgres
--

INSERT INTO "api"."team_members" ("id", "team_id", "user_id", "role", "joined_at") VALUES
	('cb3a0002-b772-4885-bac0-25d2e320ee4b', '0d4a498a-e792-4ea8-8c1d-34f22ec7d9f4', '227a70ad-7bc2-476e-9487-a7e84692a92b', 'leader', '2025-06-07 21:36:12.913486+00');


--
-- Data for Name: tools; Type: TABLE DATA; Schema: api; Owner: postgres
--

INSERT INTO "api"."tools" ("id", "name", "qr_code", "status", "assigned_to", "created_at", "category", "purchase_price", "serial_number", "project_id") VALUES
	('a1da68cd-3d6c-4d85-a58b-29aa2419af54', 'Hilti B 22-170 Nuron Battery', 'BAT-001', 'available', NULL, '2025-07-03 22:05:45', 'Batteries', 326.00, '501713725', 'a4886469-cd64-4b3a-926f-de692af65897'),
	('b6ad49c4-9036-4f88-a9cb-e44edfe1ae59', 'Test tool 1', 'TOOL-B6AD49C4', 'available', '1e43958d-81c2-4468-b567-650b208fccb5', '2025-07-03 23:34:50', 'Testing tools', 75.00, 'Test - 12345', 'c29f90c4-7009-489c-84b3-8f612094021a'),
	('f78f8386-8eb0-4669-9ed8-c28e237de567', 'Skill saw', 'CODE', 'available', NULL, '2025-05-27 01:41:10', 'Skill saws', 350.00, '12345678910', 'a4886469-cd64-4b3a-926f-de692af65897'),
	('0ded9c65-b25e-47dc-8122-6cd503245f0c', 'Hilti B 22-170 Nuron Battery', 'BAT-002', 'available', NULL, '2025-07-03 22:04:26', 'Batteries', 326.00, '433120042', 'a4886469-cd64-4b3a-926f-de692af65897'),
	('c565d3d3-293e-4dbd-bd1d-551f410142c8', 'Hilti Skill saw', 'SAW-003', 'available', NULL, '2025-05-27 01:40:29', 'Skill Saws', 350.00, '12345678910', 'a4886469-cd64-4b3a-926f-de692af65897'),
	('171ff02b-cb5a-4371-8667-b8d5baa99a61', 'Hammer', 'HAMMER-003', 'available', '1e43958d-81c2-4468-b567-650b208fccb5', '2025-05-26 17:22:14.331595', 'Hand Tools', 25.00, 'HAM-2024-003', 'a4886469-cd64-4b3a-926f-de692af65897'),
	('57009ab4-50e2-4767-894e-d2ce41784bdc', 'Cordless Drill', 'DRILL-001', 'available', '1e43958d-81c2-4468-b567-650b208fccb5', '2025-05-26 17:22:14.331595', 'Power Tools', 150.00, 'DRL-2024-001', 'c29f90c4-7009-489c-84b3-8f612094021a'),
	('36991b53-0c8a-4283-b5be-15e8d4fcf07a', 'Circular Saw', 'SAW-002', 'available', '1e43958d-81c2-4468-b567-650b208fccb5', '2025-05-26 17:22:14.331595', 'Power Tools', 200.00, 'SAW-2024-002', 'a4886469-cd64-4b3a-926f-de692af65897');


--
-- Data for Name: tool_logs; Type: TABLE DATA; Schema: api; Owner: postgres
--

INSERT INTO "api"."tool_logs" ("id", "tool_id", "user_id", "action", "timestamp", "notes", "location", "project_id") VALUES
	('16b058fe-1b52-4581-bf2f-2108e2357b8b', '171ff02b-cb5a-4371-8667-b8d5baa99a61', '1e43958d-81c2-4468-b567-650b208fccb5', 'check_out', '2025-05-29 00:38:09', 'Checked out via mobile app', 'Job Site', NULL),
	('f7684a69-0d12-488e-866e-b77f8a70aa1c', '36991b53-0c8a-4283-b5be-15e8d4fcf07a', '1e43958d-81c2-4468-b567-650b208fccb5', 'check_out', '2025-05-29 00:38:09', 'Checked out via mobile app', 'Job Site', NULL),
	('4bc12058-32e8-4d6e-a537-fb66ed35f99d', '57009ab4-50e2-4767-894e-d2ce41784bdc', '1e43958d-81c2-4468-b567-650b208fccb5', 'check_out', '2025-05-29 00:38:09', 'Checked out via mobile app', 'Job Site', NULL),
	('22ad0832-352c-417b-8473-668d47554b9a', '57009ab4-50e2-4767-894e-d2ce41784bdc', '1e43958d-81c2-4468-b567-650b208fccb5', 'check_in', '2025-05-29 01:05:22', 'Returned via mobile app', 'Job Site', 'c29f90c4-7009-489c-84b3-8f612094021a'),
	('c9b03192-56e5-498c-a5aa-528c152fbb4c', '171ff02b-cb5a-4371-8667-b8d5baa99a61', '1e43958d-81c2-4468-b567-650b208fccb5', 'check_in', '2025-05-29 01:05:22', 'Returned via mobile app', 'Job Site', 'c29f90c4-7009-489c-84b3-8f612094021a'),
	('b44f6a9f-b055-447d-a30d-2e9c5d755c6e', '36991b53-0c8a-4283-b5be-15e8d4fcf07a', '1e43958d-81c2-4468-b567-650b208fccb5', 'check_in', '2025-05-29 01:05:22', 'Returned via mobile app', 'Job Site', 'c29f90c4-7009-489c-84b3-8f612094021a'),
	('30c842c7-9276-412b-87b4-21bdf9d1307e', '57009ab4-50e2-4767-894e-d2ce41784bdc', '1e43958d-81c2-4468-b567-650b208fccb5', 'check_out', '2025-05-30 18:25:29', 'Checked out via mobile app', 'Job Site', 'c29f90c4-7009-489c-84b3-8f612094021a'),
	('e717b165-bcd9-4855-be2c-c972ebac78e6', '36991b53-0c8a-4283-b5be-15e8d4fcf07a', '1e43958d-81c2-4468-b567-650b208fccb5', 'check_out', '2025-05-30 18:25:29', 'Checked out via mobile app', 'Job Site', 'c29f90c4-7009-489c-84b3-8f612094021a'),
	('1a0a3d06-4dcd-457c-95b9-4cbebb7d4507', '171ff02b-cb5a-4371-8667-b8d5baa99a61', '1e43958d-81c2-4468-b567-650b208fccb5', 'check_out', '2025-05-30 18:25:29', 'Checked out via mobile app', 'Job Site', 'c29f90c4-7009-489c-84b3-8f612094021a'),
	('4a08f61b-09d8-4042-bd85-df632674e951', '171ff02b-cb5a-4371-8667-b8d5baa99a61', '1e43958d-81c2-4468-b567-650b208fccb5', 'check_in', '2025-05-30 18:26:34', 'Returned via mobile app', 'Job Site', 'c29f90c4-7009-489c-84b3-8f612094021a'),
	('4463beb9-53c8-4fa5-99b7-a34cd8b7663f', '36991b53-0c8a-4283-b5be-15e8d4fcf07a', '1e43958d-81c2-4468-b567-650b208fccb5', 'check_in', '2025-05-30 18:26:34', 'Returned via mobile app', 'Job Site', 'c29f90c4-7009-489c-84b3-8f612094021a'),
	('f9854d30-ba43-4800-8cbf-de96866e8edc', '57009ab4-50e2-4767-894e-d2ce41784bdc', '1e43958d-81c2-4468-b567-650b208fccb5', 'check_in', '2025-05-30 18:26:34', 'Returned via mobile app', 'Job Site', 'c29f90c4-7009-489c-84b3-8f612094021a'),
	('9e9ea067-53bb-41a5-af2f-e578d19da165', '36991b53-0c8a-4283-b5be-15e8d4fcf07a', '1e43958d-81c2-4468-b567-650b208fccb5', 'check_out', '2025-06-20 00:57:42', 'Checked out via mobile app', 'Job Site', 'a4886469-cd64-4b3a-926f-de692af65897'),
	('a72f6010-d3b5-46ae-9e17-a0e3c5e4c73e', '36991b53-0c8a-4283-b5be-15e8d4fcf07a', '1e43958d-81c2-4468-b567-650b208fccb5', 'check_in', '2025-06-20 19:16:38', 'Returned via mobile app', 'Job Site', 'a4886469-cd64-4b3a-926f-de692af65897'),
	('650e6383-8349-4467-a22a-57a32c16fcf5', '0ded9c65-b25e-47dc-8122-6cd503245f0c', '7316dafb-c17e-4ac1-b325-ca417a991387', 'created', '2025-07-03 22:04:26', 'Tool added to inventory (batch)', NULL, NULL),
	('39a1cd19-5571-45fd-a6f8-0e28601ea4bb', 'a1da68cd-3d6c-4d85-a58b-29aa2419af54', '7316dafb-c17e-4ac1-b325-ca417a991387', 'created', '2025-07-03 22:05:45', 'Tool added to inventory (batch)', NULL, NULL),
	('10b3253b-59ef-4333-8d8d-0772b20634c1', 'b6ad49c4-9036-4f88-a9cb-e44edfe1ae59', '70892ad0-bb45-4946-a0cf-eea6e504c6c1', 'created', '2025-07-03 23:34:51', 'Tool added to inventory (batch)', NULL, NULL),
	('9650656e-f2ba-4a95-8793-fe2735fb18ee', 'b6ad49c4-9036-4f88-a9cb-e44edfe1ae59', '1e43958d-81c2-4468-b567-650b208fccb5', 'check_out', '2025-07-03 23:36:10', 'Checked out via mobile app', 'Job Site', 'a4886469-cd64-4b3a-926f-de692af65897'),
	('ef43c9bb-dd55-4709-b629-e076d5efccc4', 'b6ad49c4-9036-4f88-a9cb-e44edfe1ae59', '1e43958d-81c2-4468-b567-650b208fccb5', 'check_in', '2025-07-03 23:36:59', 'Returned via mobile app', 'Job Site', 'a4886469-cd64-4b3a-926f-de692af65897');


--
-- Data for Name: user_credentials; Type: TABLE DATA; Schema: api; Owner: postgres
--

INSERT INTO "api"."user_credentials" ("id", "user_id", "title", "description", "file_path", "file_name", "file_type", "file_size", "issue_date", "expiry_date", "issuing_organization", "created_at", "updated_at") VALUES
	('68940a1b-ec3c-4b7c-bd80-81d1e71a9ee9', '70892ad0-bb45-4946-a0cf-eea6e504c6c1', 'Whmis', NULL, '70892AD0-BB45-4946-A0CF-EEA6E504C6C1/4989FBCB-3875-4E8C-AC60-1E1AA85357E8.pdf', 'WHMIS 2015 wall english certificate.pdf', 'pdf', 1048056, '2025-02-02', NULL, NULL, '2025-06-30 18:54:04+00', '2025-06-30 18:54:04+00'),
	('ba1395d3-5479-4a94-a3ce-064e65e335d3', '70892ad0-bb45-4946-a0cf-eea6e504c6c1', 'Driver’s License ', NULL, '70892AD0-BB45-4946-A0CF-EEA6E504C6C1/C2349B17-603F-4C36-824F-D4A1A9A9A4F2.jpg', 'credential_image_1751309758.0296512.jpg', 'jpg', 2254781, '2022-07-19', NULL, NULL, '2025-06-30 18:56:37+00', '2025-06-30 18:56:37+00');


--
-- Data for Name: user_positions; Type: TABLE DATA; Schema: api; Owner: postgres
--



--
-- PostgreSQL database dump complete
--

RESET ALL;
