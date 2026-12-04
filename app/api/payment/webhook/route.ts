import { NextResponse } from "next/server";
import { createClient } from "@supabase/supabase-js";
import { isPaymentNotification, mapPaymentStatus, verifyNotificationSignature } from "@/lib/payment/webhook";

export async function POST(request:Request){
 const serverKey=process.env.MIDTRANS_SERVER_KEY;
 const url=process.env.NEXT_PUBLIC_SUPABASE_URL;
 const serviceKey=process.env.SUPABASE_SERVICE_ROLE_KEY;
 if(!serverKey||!url||!serviceKey)return NextResponse.json({error:"Webhook belum dikonfigurasi."},{status:503});
 const body:unknown=await request.json().catch(()=>null);
 if(!isPaymentNotification(body))return NextResponse.json({error:"Payload tidak valid."},{status:400});
 if(!verifyNotificationSignature(body,serverKey))return NextResponse.json({error:"Signature tidak valid."},{status:401});
 const supabase=createClient(url,serviceKey);
 const mapped=mapPaymentStatus(body);
 if(!mapped)return NextResponse.json({received:true});
 const {error}=await supabase.rpc("apply_payment_notification",{p_order_id:body.order_id,p_status:mapped,p_payload:body});
 if(error)return NextResponse.json({error:"Gagal memproses notifikasi pembayaran."},{status:500});
 return NextResponse.json({received:true});
}
