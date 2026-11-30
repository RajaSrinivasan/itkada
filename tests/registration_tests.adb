with Ada.Text_IO;
with Interfaces;
with Itklib.Images;
with Itklib.Pixels.UInt16;
with Itklib.Registration.Translation;

procedure Registration_Tests is
   use type Interfaces.Unsigned_64;

   package Img is new Itklib.Images (Itklib.Pixels.UInt16, 2);
   package Align is new Itklib.Registration.Translation (Img);

   procedure Paint_Square
     (Image : in out Img.Image; X0, Y0, Side : Natural)
   is
      Width : constant Interfaces.Unsigned_64 :=
        Img.Largest_Possible_Region (Image).Extent (1);

      procedure Write (Data : in out Img.Pixel_Array) is
      begin
         for Y in Y0 .. Y0 + Side - 1 loop
            for X in X0 .. X0 + Side - 1 loop
               Data
                 (Interfaces.Unsigned_64 (X) + Interfaces.Unsigned_64 (Y) * Width) :=
                 1000;
            end loop;
         end loop;
      end Write;

      procedure Apply is new Img.With_Buffer (Write);
   begin
      Apply (Image);
   end Paint_Square;

   procedure Expect (Name : String; Found : Align.Offset; X, Y, Tol : Long_Float) is
   begin
      if abs (Found.X - X) > Tol or else abs (Found.Y - Y) > Tol then
         Ada.Text_IO.Put_Line
           (Name & " got" & Found.X'Image & Found.Y'Image & " expected" & X'Image & Y'Image);
         raise Program_Error with Name & " missed the expected translation";
      end if;
      Ada.Text_IO.Put_Line (Name & " " & Found.X'Image & Found.Y'Image);
   end Expect;

   Fixed : Img.Image := Img.Create ([64, 64]);
   Moving : Img.Image := Img.Create ([64, 64]);
   Same : Img.Image := Img.Create ([64, 64]);
begin
   Paint_Square (Fixed, 20, 20, 12);
   Paint_Square (Moving, 24, 17, 12);
   Paint_Square (Same, 20, 20, 12);
   Expect ("shift", Align.Align (Fixed, Moving), 4.0, -3.0, 0.1);
   Expect ("identity", Align.Align (Fixed, Same), 0.0, 0.0, 0.1);
   Ada.Text_IO.Put_Line ("registration tests passed");
end Registration_Tests;
