package Itklib.IO with SPARK_Mode => Off is
   --  PNG readers force PNGImageIO. Volume_Reader and Volume_Writer let
   --  ITK's ImageIOFactory choose NIfTI, MetaImage, NRRD, or PNG from the
   --  file name. DICOM series reading is Itklib.IO.DICOM.
end Itklib.IO;
